import Foundation
import AppKit

public struct GitHubReleaseInfo: Sendable, Equatable, Codable {
    public let tagName: String
    public let version: String
    public let title: String
    public let releaseNotes: String
    public let publishedAt: String
    public let htmlURL: URL
    public let dmgAssetURL: URL?
    public let dmgAssetName: String?
    public let dmgAssetSizeBytes: Int64?

    public var formattedSize: String? {
        guard let bytes = dmgAssetSizeBytes, bytes > 0 else { return nil }
        let mb = Double(bytes) / (1024.0 * 1024.0)
        return String(format: "%.1f MB", mb)
    }
}

public enum UpdateCheckState: Sendable, Equatable {
    case idle
    case checking
    case upToDate(currentVersion: String, checkedAt: String)
    case updateAvailable(GitHubReleaseInfo)
    case downloading(GitHubReleaseInfo, progress: Double, downloadedMB: Double, totalMB: Double)
    case installing(GitHubReleaseInfo, statusMessage: String)
    case failed(message: String)

    public var stateKey: String {
        switch self {
        case .idle: return "idle"
        case .checking: return "checking"
        case .upToDate: return "upToDate"
        case .updateAvailable: return "updateAvailable"
        case .downloading: return "downloading"
        case .installing: return "installing"
        case .failed: return "failed"
        }
    }
}

@MainActor
public final class AppUpdateManager: ObservableObject {
    public static let shared = AppUpdateManager()

    public static let repoOwner = "Rabbit-Spec"
    public static let repoName = "Portal-High-Bitrate-macOS"
    public static let repoWebURL = URL(string: "https://github.com/Rabbit-Spec/Portal-High-Bitrate-macOS")!
    public static let releasesWebURL = URL(string: "https://github.com/Rabbit-Spec/Portal-High-Bitrate-macOS/releases")!
    public static let latestReleaseAPIURL = URL(string: "https://api.github.com/repos/Rabbit-Spec/Portal-High-Bitrate-macOS/releases/latest")!
    public static let tagsAPIURL = URL(string: "https://api.github.com/repos/Rabbit-Spec/Portal-High-Bitrate-macOS/tags")!

    @Published public var state: UpdateCheckState = .idle
    @Published public var availableRelease: GitHubReleaseInfo? = nil
    @Published public var autoUpdateCheckEnabled: Bool = true {
        didSet {
            UserDefaults.standard.set(autoUpdateCheckEnabled, forKey: Self.autoCheckEnabledKey)
            if autoUpdateCheckEnabled {
                startSlotMonitorIfNeeded()
            } else {
                stopSlotMonitor()
            }
        }
    }

    private var downloadTask: Task<Void, Never>? = nil
    private var currentDownloadTask: URLSessionDownloadTask? = nil
    private var currentURLSession: URLSession? = nil
    private var activeDownloadId = UUID()
    private var slotMonitorTimer: Timer? = nil

    private static let autoCheckEnabledKey = "PHB_Update_AutoCheckEnabled"
    private static let lastAutoSlotKey = "PHB_Update_LastAutoSlot"
    private static let releaseETagKey = "PHB_Update_ReleaseETag"
    private static let cachedReleaseDataKey = "PHB_Update_CachedReleaseJSON"
    private static let rateLimitResetKey = "PHB_Update_RateLimitReset"
    private static let attemptedInstallVersionKey = "PHB_Update_AttemptedInstallVersion"

    public var attemptedInstallVersion: String? = UserDefaults.standard.string(forKey: "PHB_Update_AttemptedInstallVersion") {
        didSet {
            if let attemptedInstallVersion {
                UserDefaults.standard.set(attemptedInstallVersion, forKey: Self.attemptedInstallVersionKey)
            } else {
                UserDefaults.standard.removeObject(forKey: Self.attemptedInstallVersionKey)
            }
        }
    }

    private static func otaStagingDirectory() throws -> URL {
        let dir = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Caches/com.rabbit.portal-high-bitrate/OTAUpdate", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        } else {
            try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: dir.path)
        }
        return dir
    }

    public var hasUpdateAvailable: Bool {
        availableRelease != nil
    }

    private init() {
        if UserDefaults.standard.object(forKey: Self.autoCheckEnabledKey) != nil {
            self.autoUpdateCheckEnabled = UserDefaults.standard.bool(forKey: Self.autoCheckEnabledKey)
        }
        if let attempted = attemptedInstallVersion,
           !Self.isVersion(attempted, newerThan: AppEnvironmentInfo.version) {
            self.attemptedInstallVersion = nil
        }
        if let cached = Self.loadCachedRelease(),
           Self.isVersion(cached.version, newerThan: AppEnvironmentInfo.version) {
            self.availableRelease = cached
            if self.attemptedInstallVersion != cached.version {
                self.state = .updateAvailable(cached)
            }
        }
        if self.autoUpdateCheckEnabled {
            startSlotMonitorIfNeeded()
        }
    }

    public static func currentDailySlotKey(for date: Date = Date()) -> String? {
        let cal = Calendar.current
        let hour = cal.component(.hour, from: date)
        let period: String
        if hour >= 6 && hour < 13 {
            period = "AM"
        } else if hour >= 18 && hour < 24 {
            period = "PM"
        } else {
            return nil
        }
        let comps = cal.dateComponents([.year, .month, .day], from: date)
        guard let y = comps.year, let m = comps.month, let d = comps.day else { return nil }
        return String(format: "%04d-%02d-%02d-%@", y, m, d, period)
    }

    public func startSlotMonitorIfNeeded() {
        guard autoUpdateCheckEnabled else { return }
        guard slotMonitorTimer == nil else { return }
        slotMonitorTimer = Timer.scheduledTimer(withTimeInterval: 1800, repeats: true) { _ in
            Task { @MainActor in
                AppUpdateManager.shared.checkForUpdatesIfScheduledSlotDue()
            }
        }
    }

    public func stopSlotMonitor() {
        slotMonitorTimer?.invalidate()
        slotMonitorTimer = nil
    }

    public func pauseForSleep() {
        stopSlotMonitor()
    }

    public func resumeFromWake() {
        if autoUpdateCheckEnabled {
            startSlotMonitorIfNeeded()
            checkForUpdatesIfScheduledSlotDue()
        }
    }

    public func checkForUpdatesIfScheduledSlotDue() {
        guard autoUpdateCheckEnabled else { return }
        guard let slotKey = Self.currentDailySlotKey() else { return }
        let lastSlot = UserDefaults.standard.string(forKey: Self.lastAutoSlotKey)
        guard lastSlot != slotKey else { return }

        let resetAt = UserDefaults.standard.double(forKey: Self.rateLimitResetKey)
        if resetAt > Date().timeIntervalSince1970 {
            return
        }

        if case .checking = state { return }
        if case .downloading = state { return }
        if case .installing = state { return }

        UserDefaults.standard.set(slotKey, forKey: Self.lastAutoSlotKey)
        performUpdateCheck(userInitiated: false, forceRefresh: false, isScheduledAuto: true)
    }

    public func checkForUpdates(userInitiated: Bool = true, forceRefresh: Bool = false) {
        if userInitiated {
            self.attemptedInstallVersion = nil
            AppNavigationState.shared.openUpdateModal()
        }

        if !forceRefresh, case .updateAvailable = state {
            return
        }

        performUpdateCheck(userInitiated: userInitiated, forceRefresh: forceRefresh, isScheduledAuto: false)
    }

    private func performUpdateCheck(userInitiated: Bool, forceRefresh: Bool, isScheduledAuto: Bool) {
        if case .checking = state { return }
        if case .downloading = state { return }
        if case .installing = state { return }

        if !isScheduledAuto {
            state = .checking
        }

        Task { @MainActor in
            do {
                let releaseInfo = try await Self.fetchLatestReleaseFromGitHub()
                let nowStr = Self.currentTimestampString()

                if let info = releaseInfo {
                    if Self.isVersion(info.version, newerThan: AppEnvironmentInfo.version) {
                        self.availableRelease = info
                        self.state = .updateAvailable(info)
                    } else {
                        self.availableRelease = nil
                        if !isScheduledAuto || !self.hasUpdateAvailable {
                            self.state = .upToDate(currentVersion: AppEnvironmentInfo.version, checkedAt: nowStr)
                        }
                    }
                } else {
                    self.availableRelease = nil
                    self.state = .upToDate(currentVersion: AppEnvironmentInfo.version, checkedAt: nowStr)
                }
            } catch {
                if !isScheduledAuto {
                    self.state = .failed(message: error.localizedDescription)
                }
            }
        }
    }

    public func cancelDownload() {
        activeDownloadId = UUID()
        downloadTask?.cancel()
        downloadTask = nil
        currentDownloadTask?.cancel()
        currentDownloadTask = nil
        currentURLSession?.invalidateAndCancel()
        currentURLSession = nil
        if let rel = availableRelease {
            state = .updateAvailable(rel)
        } else {
            state = .idle
        }
    }

    public func downloadAndInstall(_ release: GitHubReleaseInfo) {
        let newDownloadId = UUID()
        self.activeDownloadId = newDownloadId

        downloadTask?.cancel()
        downloadTask = nil
        currentDownloadTask?.cancel()
        currentDownloadTask = nil
        currentURLSession?.invalidateAndCancel()
        currentURLSession = nil

        let fallbackURLString = "https://github.com/\(Self.repoOwner)/\(Self.repoName)/releases/download/\(release.tagName)/Portal-High-Bitrate-v\(release.version).dmg"
        guard let targetURL = release.dmgAssetURL ?? URL(string: fallbackURLString) else {
            NSWorkspace.shared.open(release.htmlURL)
            return
        }

        let expectedBytes = Double(release.dmgAssetSizeBytes ?? 14_000_000)
        let initTotalMB = max(1.0, expectedBytes / 1_048_576.0)
        self.state = .downloading(release, progress: 0.02, downloadedMB: 0.0, totalMB: initTotalMB)

        downloadTask = Task { @MainActor [weak self] in
            guard let self = self else { return }
            do {
                let stagingDir = try Self.otaStagingDirectory()
                let safeVersionFile = release.version.replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "..", with: "_")
                let destDMGPath = stagingDir.appendingPathComponent("Portal-High-Bitrate-Update-v\(safeVersionFile).dmg").path

                var request = URLRequest(url: targetURL)
                request.setValue("Portal-High-Bitrate/\(AppEnvironmentInfo.version)", forHTTPHeaderField: "User-Agent")
                request.timeoutInterval = 120

                let tempDownloadedURL: URL = try await withTaskCancellationHandler {
                    try await withCheckedThrowingContinuation { continuation in
                        let coordinator = DownloadCoordinator(
                            expectedBytes: expectedBytes,
                            stagingDirectory: stagingDir,
                            onProgress: { [weak self] prog, dlMB, totMB in
                                DispatchQueue.main.async { [weak self] in
                                    guard let self = self, self.activeDownloadId == newDownloadId else { return }
                                    self.state = .downloading(release, progress: prog, downloadedMB: dlMB, totalMB: totMB)
                                }
                            },
                            continuation: continuation
                        )

                        let sessionConfig = URLSessionConfiguration.default
                        let session = URLSession(configuration: sessionConfig, delegate: coordinator, delegateQueue: nil)
                        let task = session.downloadTask(with: request)
                        self.currentURLSession = session
                        self.currentDownloadTask = task
                        task.resume()
                    }
                } onCancel: { [weak self] in
                    DispatchQueue.main.async { [weak self] in
                        guard let self = self, self.activeDownloadId == newDownloadId else { return }
                        self.currentDownloadTask?.cancel()
                        self.currentDownloadTask = nil
                        self.currentURLSession?.invalidateAndCancel()
                        self.currentURLSession = nil
                    }
                }

                guard self.activeDownloadId == newDownloadId else { return }
                self.currentDownloadTask = nil
                self.currentURLSession = nil

                try? FileManager.default.removeItem(atPath: destDMGPath)
                try FileManager.default.moveItem(at: tempDownloadedURL, to: URL(fileURLWithPath: destDMGPath))

                let finalFileSize = (try? FileManager.default.attributesOfItem(atPath: destDMGPath)[.size] as? Int64) ?? Int64(expectedBytes)
                let finalMB = Double(finalFileSize) / 1_048_576.0
                self.state = .downloading(release, progress: 1.0, downloadedMB: finalMB, totalMB: finalMB)

                try? await Task.sleep(nanoseconds: 250_000_000)

                guard self.activeDownloadId == newDownloadId else { return }
                self.state = .installing(release, statusMessage: L("正在挂载更新镜像并校验签名…", "Mounting update disk image and verifying signature…"))
                try await Self.mountAndReplaceApp(dmgPath: destDMGPath, release: release, stagingDir: stagingDir)
                self.attemptedInstallVersion = release.version
            } catch is CancellationError {
                if self.activeDownloadId == newDownloadId {
                    self.state = .updateAvailable(release)
                }
            } catch {
                guard self.activeDownloadId == newDownloadId else { return }
                self.attemptedInstallVersion = nil
                if (error as NSError).code == NSURLErrorCancelled {
                    self.state = .updateAvailable(release)
                } else {
                    self.state = .failed(message: error.localizedDescription)
                }
            }
        }
    }

    // MARK: - GitHub API Fetching & ETag Cache

    private static func loadCachedRelease() -> GitHubReleaseInfo? {
        guard let data = UserDefaults.standard.data(forKey: cachedReleaseDataKey) else { return nil }
        return try? JSONDecoder().decode(GitHubReleaseInfo.self, from: data)
    }

    private static func saveCachedRelease(_ info: GitHubReleaseInfo, etag: String?) {
        if let data = try? JSONEncoder().encode(info) {
            UserDefaults.standard.set(data, forKey: cachedReleaseDataKey)
        }
        if let etag, !etag.isEmpty {
            UserDefaults.standard.set(etag, forKey: releaseETagKey)
        }
    }

    private static func fetchLatestReleaseFromGitHub() async throws -> GitHubReleaseInfo? {
        var request = URLRequest(url: latestReleaseAPIURL)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("Portal-High-Bitrate/\(AppEnvironmentInfo.version)", forHTTPHeaderField: "User-Agent")
        if let cachedETag = UserDefaults.standard.string(forKey: releaseETagKey),
           loadCachedRelease() != nil,
           !cachedETag.isEmpty {
            request.setValue(cachedETag, forHTTPHeaderField: "If-None-Match")
        }
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.timeoutInterval = 12

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw NSError(domain: "AppUpdateManager", code: -1, userInfo: [NSLocalizedDescriptionKey: L("无效的网络响应。", "Invalid network response.")])
        }

        if http.statusCode == 304, let cached = loadCachedRelease() {
            UserDefaults.standard.removeObject(forKey: rateLimitResetKey)
            return cached
        }

        if http.statusCode == 200 {
            UserDefaults.standard.removeObject(forKey: rateLimitResetKey)
            if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
               let parsed = parseReleaseJSON(json) {
                let etag = http.value(forHTTPHeaderField: "ETag")
                saveCachedRelease(parsed, etag: etag)
                return parsed
            }
        }

        if http.statusCode == 403 || http.statusCode == 429 {
            var resetHint = L("稍后", "later")
            if let resetRaw = http.value(forHTTPHeaderField: "X-RateLimit-Reset"),
               let resetEpoch = TimeInterval(resetRaw),
               resetEpoch > Date().timeIntervalSince1970 {
                UserDefaults.standard.set(resetEpoch, forKey: rateLimitResetKey)
                let fmt = DateFormatter()
                fmt.dateFormat = "HH:mm"
                let timeStr = fmt.string(from: Date(timeIntervalSince1970: resetEpoch))
                resetHint = L("\(timeStr) 后", "after \(timeStr)")
            } else {
                UserDefaults.standard.set(Date().timeIntervalSince1970 + 1800, forKey: rateLimitResetKey)
            }
            throw NSError(
                domain: "AppUpdateManager",
                code: http.statusCode,
                userInfo: [NSLocalizedDescriptionKey: L("GitHub API 访问频率受限 (HTTP \(http.statusCode))，请于\(resetHint)再试或直接前往 Releases 页面下载。",
                                                       "GitHub API rate limit reached (HTTP \(http.statusCode)). Retry \(resetHint) or download from Releases.")]
            )
        }

        if http.statusCode == 404 {
            return try await fetchLatestTagFromGitHub()
        }

        throw NSError(
            domain: "AppUpdateManager",
            code: http.statusCode,
            userInfo: [NSLocalizedDescriptionKey: L("连接 GitHub Releases 失败 (HTTP \(http.statusCode))，请检查网络或代理设置。",
                                                   "Failed to reach GitHub Releases (HTTP \(http.statusCode)). Check your network or proxy settings.")]
        )
    }

    private static func fetchLatestTagFromGitHub() async throws -> GitHubReleaseInfo? {
        var request = URLRequest(url: tagsAPIURL)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("Portal-High-Bitrate/\(AppEnvironmentInfo.version)", forHTTPHeaderField: "User-Agent")
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.timeoutInterval = 12

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { return nil }
        if http.statusCode == 404 {
            return nil
        }
        guard http.statusCode == 200,
              let tags = try JSONSerialization.jsonObject(with: data) as? [[String: Any]],
              let firstTag = tags.first,
              let tagName = firstTag["name"] as? String else {
            return nil
        }

        let cleanVer = normalizeVersion(tagName)
        guard let dmgURL = URL(string: "https://github.com/\(repoOwner)/\(repoName)/releases/download/\(tagName)/Portal-High-Bitrate-v\(cleanVer).dmg") else {
            return nil
        }
        var headReq = URLRequest(url: dmgURL)
        headReq.httpMethod = "HEAD"
        headReq.setValue("Portal-High-Bitrate/\(AppEnvironmentInfo.version)", forHTTPHeaderField: "User-Agent")
        headReq.cachePolicy = .reloadIgnoringLocalCacheData
        headReq.timeoutInterval = 8
        guard let (_, headResp) = try? await URLSession.shared.data(for: headReq),
              let headHTTP = headResp as? HTTPURLResponse,
              (200..<400).contains(headHTTP.statusCode) else {
            return nil
        }
        let htmlURL = URL(string: "https://github.com/\(repoOwner)/\(repoName)/releases/tag/\(tagName)") ?? releasesWebURL

        return GitHubReleaseInfo(
            tagName: tagName,
            version: cleanVer,
            title: "Portal High Bitrate \(tagName)",
            releaseNotes: L("GitHub 标签版本 \(tagName) 已发布。点击「立即下载并安装更新」即可下载并安装最新版本。",
                            "GitHub tag \(tagName) is available. Click Download & Install to update."),
            publishedAt: currentTimestampString(),
            htmlURL: htmlURL,
            dmgAssetURL: dmgURL,
            dmgAssetName: "Portal-High-Bitrate-v\(cleanVer).dmg",
            dmgAssetSizeBytes: nil
        )
    }

    private static func parseReleaseJSON(_ json: [String: Any]) -> GitHubReleaseInfo? {
        guard let tagName = json["tag_name"] as? String else { return nil }
        let cleanVer = normalizeVersion(tagName)
        let name = (json["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let title = (name?.isEmpty == false) ? name! : "Portal High Bitrate \(tagName)"
        let rawBody = (json["body"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let body = rawBody.isEmpty ? L("• 性能优化与体验改进。", "• Performance and reliability improvements.") : rawBody

        let publishedRaw = (json["published_at"] as? String) ?? ""
        let publishedFormatted = formatISO8601Date(publishedRaw)

        let htmlURLStr = (json["html_url"] as? String) ?? "https://github.com/\(repoOwner)/\(repoName)/releases"
        let htmlURL = URL(string: htmlURLStr) ?? releasesWebURL

        var dmgURL: URL? = nil
        var dmgName: String? = nil
        var dmgSize: Int64? = nil

        if let assets = json["assets"] as? [[String: Any]] {
            for asset in assets {
                if let assetName = asset["name"] as? String,
                   let downloadStr = asset["browser_download_url"] as? String,
                   let url = URL(string: downloadStr),
                   assetName.lowercased().hasSuffix(".dmg") {
                    dmgURL = url
                    dmgName = assetName
                    if let sz = asset["size"] as? Int64 {
                        dmgSize = sz
                    } else if let szInt = asset["size"] as? Int {
                        dmgSize = Int64(szInt)
                    }
                    break
                }
            }
        }

        return GitHubReleaseInfo(
            tagName: tagName,
            version: cleanVer,
            title: title,
            releaseNotes: body,
            publishedAt: publishedFormatted,
            htmlURL: htmlURL,
            dmgAssetURL: dmgURL,
            dmgAssetName: dmgName,
            dmgAssetSizeBytes: dmgSize
        )
    }

    // MARK: - In-Place DMG Mounting & App Replacement

    private static func shellSingleQuoted(_ s: String) -> String {
        "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    private static func mountAndReplaceApp(dmgPath: String, release: GitHubReleaseInfo, stagingDir: URL) async throws {
        let mountPoint = stagingDir.appendingPathComponent("mount", isDirectory: true).path

        let mountedAppPath: String = try await Task.detached(priority: .userInitiated) {
            let detachOld = Process()
            detachOld.executableURL = URL(fileURLWithPath: "/usr/bin/hdiutil")
            detachOld.arguments = ["detach", mountPoint, "-force"]
            detachOld.standardOutput = FileHandle.nullDevice
            detachOld.standardError = FileHandle.nullDevice
            try? detachOld.run()
            detachOld.waitUntilExit()

            let attach = Process()
            attach.executableURL = URL(fileURLWithPath: "/usr/bin/hdiutil")
            attach.arguments = ["attach", "-nobrowse", "-readonly", "-mountpoint", mountPoint, dmgPath]
            attach.standardOutput = FileHandle.nullDevice
            attach.standardError = FileHandle.nullDevice
            try attach.run()
            attach.waitUntilExit()

            guard attach.terminationStatus == 0 else {
                throw NSError(
                    domain: "AppUpdateManager",
                    code: Int(attach.terminationStatus),
                    userInfo: [NSLocalizedDescriptionKey: L("挂载更新镜像失败，已为您下载至 \(dmgPath)。",
                                                           "Failed to mount update image. Saved at \(dmgPath).")]
                )
            }

            let fm = FileManager.default
            let candidates = [
                "\(mountPoint)/Portal High Bitrate.app",
                "\(mountPoint)/Portal-High-Bitrate.app"
            ]
            var foundAppPath = candidates.first(where: { fm.fileExists(atPath: $0) })
            if foundAppPath == nil, let items = try? fm.contentsOfDirectory(atPath: mountPoint) {
                if let firstApp = items.first(where: { $0.hasSuffix(".app") }) {
                    foundAppPath = "\(mountPoint)/\(firstApp)"
                }
            }

            guard let resolvedAppPath = foundAppPath else {
                throw NSError(
                    domain: "AppUpdateManager",
                    code: -3,
                    userInfo: [NSLocalizedDescriptionKey: L("更新镜像内未找到应用程序包，已为您下载至 \(dmgPath)。",
                                                           "App bundle not found inside disk image. Saved at \(dmgPath).")]
                )
            }

            let verifyProc = Process()
            verifyProc.executableURL = URL(fileURLWithPath: "/usr/bin/codesign")
            verifyProc.arguments = ["--verify", "--deep", "--strict", resolvedAppPath]
            verifyProc.standardOutput = FileHandle.nullDevice
            verifyProc.standardError = FileHandle.nullDevice
            try? verifyProc.run()
            verifyProc.waitUntilExit()

            let infoProc = Process()
            infoProc.executableURL = URL(fileURLWithPath: "/usr/bin/codesign")
            infoProc.arguments = ["-dv", resolvedAppPath]
            let infoErrPipe = Pipe()
            infoProc.standardOutput = FileHandle.nullDevice
            infoProc.standardError = infoErrPipe
            var signInfoText = ""
            if (try? infoProc.run()) != nil {
                let errData = infoErrPipe.fileHandleForReading.readDataToEndOfFile()
                infoProc.waitUntilExit()
                signInfoText = String(data: errData, encoding: .utf8) ?? ""
            }

            let isSignatureValid = (verifyProc.terminationStatus == 0) &&
                infoProc.terminationStatus == 0 &&
                signInfoText.contains("Identifier=com.rabbit.portal-high-bitrate")

            if !isSignatureValid {
                let detachBad = Process()
                detachBad.executableURL = URL(fileURLWithPath: "/usr/bin/hdiutil")
                detachBad.arguments = ["detach", mountPoint, "-force"]
                detachBad.standardOutput = FileHandle.nullDevice
                detachBad.standardError = FileHandle.nullDevice
                try? detachBad.run()
                detachBad.waitUntilExit()

                throw NSError(
                    domain: "AppUpdateManager",
                    code: -2,
                    userInfo: [NSLocalizedDescriptionKey: L("更新包签名校验失败，已中止安装。",
                                                           "Update package signature verification failed. Installation aborted.")]
                )
            }

            return resolvedAppPath
        }.value

        AppUpdateManager.shared.state = .installing(release, statusMessage: L("正在替换应用并准备重启 Portal High Bitrate…",
                                                                              "Replacing app bundle and restarting Portal High Bitrate…"))
        PortalRelayManager.shared.stopRelaySynchronouslyForTermination()
        try? await Task.sleep(nanoseconds: 400_000_000)

        let currentBundlePath = Bundle.main.bundlePath
        let targetAppPath: String = {
            if currentBundlePath.hasSuffix(".app") && FileManager.default.isWritableFile(atPath: (currentBundlePath as NSString).deletingLastPathComponent) {
                return currentBundlePath
            }
            return "/Applications/Portal High Bitrate.app"
        }()

        let updaterScriptPath = stagingDir.appendingPathComponent("portal_high_bitrate_ota_updater.sh").path
        let qTarget = shellSingleQuoted(targetAppPath)
        let qParent = shellSingleQuoted((targetAppPath as NSString).deletingLastPathComponent)
        let qMounted = shellSingleQuoted(mountedAppPath)
        let qMount = shellSingleQuoted(mountPoint)
        let qDmg = shellSingleQuoted(dmgPath)
        let scriptContent = """
        #!/bin/bash
        sleep 0.8
        /usr/bin/killall -TERM Portal-High-Bitrate 2>/dev/null || true
        sleep 0.4
        TARGET=\(qTarget)
        PARENT=\(qParent)
        MOUNTED=\(qMounted)
        STAGE_NEW="$PARENT/.PortalHighBitrate.app.new.$$"
        STAGE_BAK="$PARENT/.PortalHighBitrate.app.bak.$$"
        rm -rf "$STAGE_NEW" "$STAGE_BAK"
        if /usr/bin/ditto "$MOUNTED" "$STAGE_NEW" || cp -R "$MOUNTED" "$STAGE_NEW"; then
          /usr/bin/xattr -cr "$STAGE_NEW" 2>/dev/null || true
          if [ -e "$TARGET" ]; then
            mv "$TARGET" "$STAGE_BAK" || { rm -rf "$STAGE_NEW"; exit 1; }
          fi
          if mv "$STAGE_NEW" "$TARGET"; then
            rm -rf "$STAGE_BAK"
          else
            if [ -e "$STAGE_BAK" ]; then
              mv "$STAGE_BAK" "$TARGET"
            fi
            rm -rf "$STAGE_NEW"
            exit 1
          fi
        else
          rm -rf "$STAGE_NEW"
          exit 1
        fi
        /usr/bin/hdiutil detach \(qMount) -force >/dev/null 2>&1 || true
        rm -f \(qDmg)
        /usr/bin/open "$TARGET"
        """

        try scriptContent.write(toFile: updaterScriptPath, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: updaterScriptPath)

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/bin/bash")
        proc.arguments = [updaterScriptPath]
        try proc.run()

        NSApplication.shared.terminate(nil)
    }

    // MARK: - Version Comparison Helpers

    public static func normalizeVersion(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        while s.hasPrefix("v") || s.hasPrefix("V") {
            s.removeFirst()
        }
        return s
    }

    public static func isVersion(_ candidate: String, newerThan current: String) -> Bool {
        func parseParts(_ ver: String) -> (core: [Int], preRank: Int, preNums: [Int]) {
            var s = normalizeVersion(ver)
            if let plusIdx = s.firstIndex(of: "+") {
                s = String(s[..<plusIdx])
            }
            let coreStr: String
            let preStr: String?
            if let dashIdx = s.firstIndex(of: "-") {
                coreStr = String(s[..<dashIdx])
                let tail = String(s[s.index(after: dashIdx)...]).lowercased()
                preStr = tail.isEmpty ? nil : tail
            } else {
                coreStr = s
                preStr = nil
            }
            let core = coreStr.split(separator: ".").map { seg in
                Int(String(seg.prefix(while: { $0.isNumber }))) ?? 0
            }
            guard let preStr else {
                return (core, Int.max, [])
            }
            let rank: Int
            if preStr.hasPrefix("alpha") { rank = 1 }
            else if preStr.hasPrefix("dev") || preStr.hasPrefix("nightly") || preStr.hasPrefix("canary") { rank = 2 }
            else if preStr.hasPrefix("beta") { rank = 3 }
            else if preStr.hasPrefix("pre") { rank = 4 }
            else if preStr.hasPrefix("rc") { rank = 5 }
            else { rank = 4 }
            var nums: [Int] = []
            if let regex = try? NSRegularExpression(pattern: "\\d+") {
                for m in regex.matches(in: preStr, range: NSRange(preStr.startIndex..., in: preStr)) {
                    if let r = Range(m.range, in: preStr), let v = Int(preStr[r]) {
                        nums.append(v)
                    }
                }
            }
            return (core, rank, nums)
        }

        let c = parseParts(candidate)
        let cur = parseParts(current)
        let maxCount = max(c.core.count, cur.core.count)
        for i in 0..<maxCount {
            let v1 = i < c.core.count ? c.core[i] : 0
            let v2 = i < cur.core.count ? cur.core[i] : 0
            if v1 != v2 {
                return v1 > v2
            }
        }
        if c.preRank != cur.preRank {
            return c.preRank > cur.preRank
        }
        let maxPre = max(c.preNums.count, cur.preNums.count)
        for i in 0..<maxPre {
            let v1 = i < c.preNums.count ? c.preNums[i] : 0
            let v2 = i < cur.preNums.count ? cur.preNums[i] : 0
            if v1 != v2 {
                return v1 > v2
            }
        }
        return false
    }

    private static func formatISO8601Date(_ iso: String) -> String {
        guard !iso.isEmpty else { return currentTimestampString() }
        let isoFormatter = ISO8601DateFormatter()
        if let date = isoFormatter.date(from: iso) {
            let df = DateFormatter()
            df.dateFormat = "yyyy-MM-dd HH:mm"
            return df.string(from: date)
        }
        return iso
    }

    private static func currentTimestampString() -> String {
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd HH:mm"
        return df.string(from: Date())
    }
}

private final class DownloadCoordinator: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    private let expectedBytes: Double
    private let stagingDirectory: URL
    private let onProgress: @Sendable (Double, Double, Double) -> Void
    private let continuation: CheckedContinuation<URL, Error>
    private var isResumed = false
    private var lastReportTime: TimeInterval = 0
    private let lock = NSLock()

    init(
        expectedBytes: Double,
        stagingDirectory: URL,
        onProgress: @escaping @Sendable (Double, Double, Double) -> Void,
        continuation: CheckedContinuation<URL, Error>
    ) {
        self.expectedBytes = expectedBytes
        self.stagingDirectory = stagingDirectory
        self.onProgress = onProgress
        self.continuation = continuation
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64,
        totalBytesExpectedToWrite: Int64
    ) {
        let now = ProcessInfo.processInfo.systemUptime
        lock.lock()
        let shouldReport = (now - lastReportTime >= 0.08) || (totalBytesExpectedToWrite > 0 && totalBytesWritten >= totalBytesExpectedToWrite)
        if shouldReport {
            lastReportTime = now
        }
        lock.unlock()

        if shouldReport {
            let total = totalBytesExpectedToWrite > 0 ? Double(totalBytesExpectedToWrite) : expectedBytes
            let downloadedMB = Double(totalBytesWritten) / 1_048_576.0
            let totalMB = max(0.5, total / 1_048_576.0)
            let prog = min(0.98, max(0.02, Double(totalBytesWritten) / total))
            onProgress(prog, downloadedMB, totalMB)
        }
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        let tempTarget = stagingDirectory.appendingPathComponent("Portal-High-Bitrate-Update-\(UUID().uuidString).dmg")
        do {
            try? FileManager.default.removeItem(at: tempTarget)
            try FileManager.default.copyItem(at: location, to: tempTarget)
            lock.lock()
            defer { lock.unlock() }
            if !isResumed {
                isResumed = true
                continuation.resume(returning: tempTarget)
            }
        } catch {
            lock.lock()
            defer { lock.unlock() }
            if !isResumed {
                isResumed = true
                continuation.resume(throwing: error)
            }
        }
        session.finishTasksAndInvalidate()
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let error = error {
            lock.lock()
            defer { lock.unlock() }
            if !isResumed {
                isResumed = true
                continuation.resume(throwing: error)
            }
        }
        session.finishTasksAndInvalidate()
    }
}
