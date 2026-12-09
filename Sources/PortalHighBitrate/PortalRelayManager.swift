import Foundation
import AppKit
import CoreGraphics
import Darwin
import IOKit.pwr_mgt
import IOKit.ps
import Network
@preconcurrency import UserNotifications

public enum PortalSleepPreventMode: String, CaseIterable, Identifiable, Sendable {
    case always = "always"
    case scheduled = "scheduled"
    case idleTimeout = "idle_timeout"

    public var id: String { rawValue }

    public var shortTitle: String {
        switch self {
        case .always: return "全天"
        case .scheduled: return "指定时段"
        case .idleTimeout: return "闲置释放"
        }
    }
}

public enum PortalPowerCondition: String, CaseIterable, Identifiable, Sendable {
    case acOnly = "ac_only"
    case always = "always"

    public var id: String { rawValue }

    public var shortTitle: String {
        switch self {
        case .acOnly: return "仅插电"
        case .always: return "插电与电池"
        }
    }
}

public enum PortalRelayMode: String, CaseIterable, Identifiable, Sendable {
    case oneWayDirect = "oneway"
    case twoWayTelemetry = "twoway"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .oneWayDirect: return "直连模式 (推荐)"
        case .twoWayTelemetry: return "双向验证"
        }
    }

    public var shortLabel: String {
        switch self {
        case .oneWayDirect: return "直连模式"
        case .twoWayTelemetry: return "双向验证"
        }
    }

    public var subtitle: String {
        switch self {
        case .oneWayDirect: return "仅在握手阶段改写上行请求，视频流由 PS5 直连 Portal"
        case .twoWayTelemetry: return "双向转发以确认 PS5 接收并回报码率，开播后恢复直连"
        }
    }
}

public enum BitrateProfile: String, CaseIterable, Identifiable, Sendable {
    case mbps65 = "65 Mbps"
    case mbps100 = "100 Mbps (推荐)"
    case mbps200 = "200 Mbps"

    public var id: String { rawValue }

    public var shortTag: String {
        switch self {
        case .mbps65: return "65M"
        case .mbps100: return "100M"
        case .mbps200: return "200M"
        }
    }

    public var description: String {
        switch self {
        case .mbps65: return "高于官方默认码率，对 Wi-Fi 速率要求较低"
        case .mbps100: return "约为官方默认码率的 4 倍，适合 5GHz Wi-Fi 环境"
        case .mbps200: return "200 Mbps 上限档位，需稳定的 5GHz / 6GHz Wi-Fi 环境"
        }
    }
}

public enum SonyDeviceRole: String, Sendable, Codable {
    case ps5Host
    case portalClient
    case unknownSony
    case other
}

public enum PortalEngineState: Equatable, Sendable {
    case disabled
    case idle
    case authorizing
    case starting
    case autoWatching
    case autoBursting
    case manualListening(remainingSeconds: Int)
    case enhancingActive(bitrateTag: String)
    case stopping
    case suspendedOutOfLAN
    case needsConfiguration
    case deviceOffline
    case alreadyStreamingHint
    case error(String)

    public var badgeText: String {
        badgeText(listenRemaining: nil, cooldownRemaining: nil)
    }

    public func badgeText(listenRemaining: Int?, cooldownRemaining: Int?) -> String {
        switch self {
        case .disabled: return "未启用"
        case .idle: return "已启用"
        case .authorizing: return "等待授权…"
        case .starting: return "启动中…"
        case .autoWatching:
            if let c = cooldownRemaining, c > 0 { return "冷却中 (\(c)s)" }
            return "自动待命中"
        case .autoBursting:
            if let s = listenRemaining, s > 0 { return "握手中 (\(s)s)" }
            return "握手中…"
        case .manualListening(let s):
            let rem = listenRemaining ?? s
            return rem > 0 ? "握手中 (\(rem)s)" : "握手中…"
        case .enhancingActive(let tag): return "已生效 · \(tag)"
        case .stopping: return "停止中…"
        case .suspendedOutOfLAN: return "不在家庭网络"
        case .needsConfiguration: return "待配置 IP"
        case .deviceOffline: return "设备未在线"
        case .alreadyStreamingHint:
            if let c = cooldownRemaining, c > 0 { return "需重连 (\(c)s)" }
            return "需重连"
        case .error: return "启动异常"
        }
    }

    public func subtitle(bitrateTag: String) -> String {
        switch self {
        case .disabled:
            return "模块未启用，打开右上角开关即可使用"
        case .idle:
            return "就绪 · 可手动启动，或开启自动增强"
        case .authorizing:
            return "请在系统弹窗中验证管理员权限以完成授权"
        case .starting:
            return "正在启动监听服务…"
        case .autoWatching:
            return "后台待命中 · Portal 连接 PS5 时自动切换 \(bitrateTag)"
        case .autoBursting:
            return "已检测到 Portal 连接请求，正在协商 \(bitrateTag)…"
        case .manualListening(let s):
            return "等待 Portal 点击连接（剩余 \(s)s）"
        case .enhancingActive(let tag):
            return "当前码率 \(tag) · 视频流直连，不经过 Mac"
        case .stopping:
            return "正在恢复局域网直连…"
        case .suspendedOutOfLAN:
            return "当前不在家庭局域网，自动监听已暂停"
        case .needsConfiguration:
            return "请先扫描或填写 PS5 与 Portal IP"
        case .deviceOffline:
            return "PS5 未开机，唤醒主机后重试"
        case .alreadyStreamingHint:
            return "检测到已有串流，断开重连后生效"
        case .error(let msg):
            return msg
        }
    }
}

public struct DiscoveredDevice: Identifiable, Sendable, Codable {
    public let id: String
    public let ip: String
    public let mac: String
    public let isLikelySony: Bool
    public let role: SonyDeviceRole
    public let hostName: String?
    public let label: String
    public let confidence: Int
    public let matchReasons: [String]
    public let interfaceName: String?

    public init(
        id: String,
        ip: String,
        mac: String,
        isLikelySony: Bool,
        role: SonyDeviceRole = .other,
        hostName: String? = nil,
        label: String,
        confidence: Int = 50,
        matchReasons: [String] = [],
        interfaceName: String? = nil
    ) {
        self.id = id
        self.ip = ip
        self.mac = mac
        self.isLikelySony = isLikelySony
        self.role = role
        self.hostName = hostName
        self.label = label
        self.confidence = confidence
        self.matchReasons = matchReasons
        self.interfaceName = interfaceName
    }
}

public struct PortalLogEntry: Identifiable, Sendable, Equatable {
    public let id: UUID
    public let text: String

    public init(id: UUID = UUID(), text: String) {
        self.id = id
        self.text = text
    }
}

@MainActor
public final class PortalRelayManager: ObservableObject {
    public static let shared = PortalRelayManager()

    @Published public var engineState: PortalEngineState = .disabled
    @Published public var isRunning: Bool = false
    @Published public var isStopping: Bool = false
    @Published public var isListening: Bool = false
    @Published public var isStreamActive: Bool = false
    @Published public var autoWatchEnabled: Bool = false
    @Published public var debugModeEnabled: Bool = false
    @Published public var preventSleepInAutoWatch: Bool = true
    @Published public var sleepPreventMode: PortalSleepPreventMode = .always
    @Published public var scheduleStartHour: Int = 18
    @Published public var scheduleEndHour: Int = 1
    @Published public var idleTimeoutHours: Int = 4
    @Published public var powerCondition: PortalPowerCondition = .acOnly
    @Published public var lowBatteryThreshold: Int = 20
    @Published public var allowClamshellKeepAwake: Bool = false
    @Published public private(set) var isMacLaptop: Bool = false
    @Published public private(set) var isSleepAssertionActive: Bool = false
    @Published public private(set) var isClamshellKeepAwakeActive: Bool = false
    @Published public private(set) var sleepPreventionStatusText: String = ""
    @Published public var notificationsEnabled: Bool = true
    @Published public var relayMode: PortalRelayMode = .oneWayDirect
    @Published public var targetBitrate: BitrateProfile = .mbps100
    @Published public var selectedInterface: String = "en0"
    @Published public var activeInterfaces: [ActiveInterfaceInfo] = []
    public var selectedInterfaceInfo: ActiveInterfaceInfo? {
        activeInterfaces.first(where: { $0.name == selectedInterface })
    }
    @Published public var ps5IP: String = ""
    @Published public var portalIP: String = ""
    public var hasUnsavedIPChanges: Bool {
        let curPS5 = ps5IP.trimmingCharacters(in: .whitespacesAndNewlines)
        let curPortal = portalIP.trimmingCharacters(in: .whitespacesAndNewlines)
        return curPS5 != lastConfiguredPS5IP || curPortal != lastConfiguredPortalIP
    }
    @Published public var ps5MAC: String = ""
    @Published public var portalMAC: String = ""
    @Published public var homeGatewayMAC: String = ""
    @Published public var discoveredDevices: [DiscoveredDevice] = []
    @Published public var isScanningDevices: Bool = false
    @Published public var runWithAdmin: Bool = true
    @Published public var isCheckingForUpdates: Bool = false
    @Published public var updateStatusMessage: String? = nil
    @Published public var logs: [PortalLogEntry] = []
    @Published public var lastLogAppendAt: Date = .distantPast
    @Published public var pluginVersion: String = AppEnvironmentInfo.version
    @Published public var pluginAuthor: String = "atameric"
    @Published public var pluginRepo: String = "https://github.com/atameric/ps5-portal-high-bitrate"
    @Published public var installedCommitSHA: String = "4430daa"
    @Published public var installedCommitDate: String = "2026-10-21"
    @Published public var installedCommitMsg: String = "docs: add October 21 Raspberry Pi and mobile update"
    @Published public var lastError: String? = nil
    @Published public var preflightRemainingSeconds: Int? = nil
    @Published public var listenRemainingSeconds: Int? = nil
    @Published public var cooldownRemainingSeconds: Int? = nil
    @Published public var activeTimerLogID: UUID? = nil
    @Published public var activeTimerLogKind: String? = nil
    @Published public var activeTimerLogTotal: Int = 0
    public var isSystemAsleep: Bool = false

    private var relayProcess: Process?
    private var outputPipe: Pipe?
    private var preflightCountdownTimer: Timer?
    private var preflightDeadline: Date?
    private var preflightCountdownDuration: Int = 20
    private var listenCountdownTimer: Timer?
    private var listenDeadline: Date?
    private var listenCountdownDuration: Int = 120
    private var cooldownCountdownTimer: Timer?
    private var cooldownDeadline: Date?
    private var cooldownCountdownDuration: Int = 20
    private var logLineBuffer: Data = Data()
    private var relaySessionID: UInt64 = 0
    private var resetWorkItem: DispatchWorkItem?
    private var hasExplicitInterfaceConfig: Bool = false
    // 使用 @Published 以便 macOS 13 ObservableObject 视图在保存 IP 后即时刷新 hasUnsavedIPChanges 状态
    @Published private var lastConfiguredPS5IP: String = ""
    @Published private var lastConfiguredPortalIP: String = ""
    private var pathMonitor: NWPathMonitor?
    private let pathMonitorQueue = DispatchQueue(label: "com.rabbit.portal-high-bitrate.pathmonitor")
    private var pathDebounceTask: Task<Void, Never>?
    private var streamPresenceTask: Task<Void, Never>?
    private var pendingRestartTask: Task<Void, Never>?
    private var gatewayVerifyTask: Task<Void, Never>?
    private var macMismatchTask: Task<Void, Never>?
    private var consecutivePortalMisses: Int = 0
    private var suspendedBySleep: Bool = false
    private var sleepAssertionID: IOPMAssertionID = 0
    private var lastPortalActivityAt: Date = Date()
    private var lastSleepPolicyLogKey: String = ""
    private var internalPowerRunLoopSource: CFRunLoopSource?
    private var lowPowerModeObserver: NSObjectProtocol?
    private var sleepPolicyTimer: Timer?
    private var wakeRecoveryTask: Task<Void, Never>?
    private var clamshellDesiredState: Bool = false
    private var clamshellApplyInFlight: Bool = false
    private var clamshellLastAppliedState: Bool = false

    nonisolated private static let privilegedEngineDirectory = "/Library/Application Support/Portal-High-Bitrate"
    nonisolated private static let privilegedEnginePath = "/Library/Application Support/Portal-High-Bitrate/portal_engine"
    nonisolated private static let clamshellStateFilePath = "/Library/Application Support/Portal-High-Bitrate/portal_high_bitrate_clamshell.state"
    private let pidFilePath = "/Library/Application Support/Portal-High-Bitrate/portal_high_bitrate.pid"

    private var logFilePath: String {
        let logsDir = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Logs/Portal-High-Bitrate", isDirectory: true)
        if !FileManager.default.fileExists(atPath: logsDir.path) {
            try? FileManager.default.createDirectory(at: logsDir, withIntermediateDirectories: true)
        }
        return logsDir.appendingPathComponent("psportal.log").path
    }

    public var supportDirectoryURL: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return appSupport.appendingPathComponent("Portal-High-Bitrate", isDirectory: true)
    }

    private var configFileURL: URL {
        supportDirectoryURL.appendingPathComponent("config.json")
    }

    private var manifestFileURL: URL {
        supportDirectoryURL.appendingPathComponent("manifest.json")
    }

    private var engineFileURL: URL {
        let appSupportEngine = supportDirectoryURL.appendingPathComponent("portal_engine")
        if FileManager.default.isExecutableFile(atPath: appSupportEngine.path) {
            return appSupportEngine
        }
        if let bundleEngine = Bundle.main.resourceURL?.appendingPathComponent("portal_engine"),
           FileManager.default.isExecutableFile(atPath: bundleEngine.path) {
            return bundleEngine
        }
        return appSupportEngine
    }

    private var isBootstrapped: Bool = false

    private init() {
        activate()
    }

    public func activate() {
        if !isBootstrapped {
            bootstrapSupportDirectory()
            loadManifest()
            loadConfig()
            isBootstrapped = true
        }
        detectInterfaces()
        if case .disabled = engineState {
            transition(to: (ps5IP.isEmpty || portalIP.isEmpty) ? .needsConfiguration : .idle)
        }
        if logs.isEmpty {
            appendLog("[Portal-High-Bitrate] 插件子系统加载完成：PS Portal 串流画质增强模块 (v\(pluginVersion) · \(AppEnvironmentInfo.architectureDescription))")
        }
        startInternalPowerObserver()
        performClamshellSelfHealIfNeeded()
        startNetworkPathMonitor()
        if autoWatchEnabled {
            ensureAutoWatchRunning(reason: "插件已激活")
        } else {
            evaluateSleepPrevention(logTransition: false)
        }
    }

    public func deactivate() {
        wakeRecoveryTask?.cancel()
        wakeRecoveryTask = nil
        pendingRestartTask?.cancel()
        pendingRestartTask = nil
        gatewayVerifyTask?.cancel()
        gatewayVerifyTask = nil
        macMismatchTask?.cancel()
        macMismatchTask = nil
        pathMonitor?.cancel()
        pathMonitor = nil
        pathDebounceTask?.cancel()
        pathDebounceTask = nil
        streamPresenceTask?.cancel()
        streamPresenceTask = nil
        stopInternalPowerObserver()
        stopSleepPolicyTimer()
        releaseSleepAssertion()
        setClamshellKeepAwakeDesired(false)
        stopPreflightCountdown()
        stopListenCountdown()
        stopCooldownCountdown()
        settleActiveTimerLog()
        if isRunning || isStopping || relayProcess != nil {
            terminateCurrentEngineProcess(transitionTo: .disabled)
        }
        discoveredDevices = []
        transition(to: .disabled)
    }

    private func transition(to newState: PortalEngineState) {
        engineState = newState
        switch newState {
        case .disabled, .idle, .needsConfiguration, .suspendedOutOfLAN, .deviceOffline, .error:
            isRunning = false
            isStopping = false
            isListening = false
            isStreamActive = false
        case .authorizing, .starting, .autoWatching:
            isRunning = true
            isStopping = false
            isListening = false
            isStreamActive = false
        case .autoBursting, .manualListening:
            isRunning = true
            isStopping = false
            isListening = true
            isStreamActive = false
        case .enhancingActive:
            isRunning = autoWatchEnabled
            isStopping = false
            isListening = false
            isStreamActive = true
        case .alreadyStreamingHint:
            isRunning = autoWatchEnabled
            isStopping = false
            isListening = false
            isStreamActive = false
        case .stopping:
            isStopping = true
            isListening = false
            isStreamActive = false
        }
        evaluateSleepPrevention(logTransition: true)
    }

    private func startPreflightCountdown(seconds: Int = 20) {
        preflightCountdownTimer?.invalidate()
        preflightCountdownDuration = max(1, seconds)
        preflightDeadline = Date().addingTimeInterval(TimeInterval(preflightCountdownDuration))
        preflightRemainingSeconds = preflightCountdownDuration

        let timer = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                guard self.isRunning, let deadline = self.preflightDeadline else {
                    self.stopPreflightCountdown()
                    return
                }
                let remaining = max(0, min(self.preflightCountdownDuration, Int(ceil(deadline.timeIntervalSinceNow))))
                if self.preflightRemainingSeconds != remaining {
                    self.preflightRemainingSeconds = remaining
                }
                if remaining <= 0 {
                    self.preflightCountdownTimer?.invalidate()
                    self.preflightCountdownTimer = nil
                }
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        preflightCountdownTimer = timer
    }

    private func stopPreflightCountdown() {
        preflightCountdownTimer?.invalidate()
        preflightCountdownTimer = nil
        preflightDeadline = nil
        preflightRemainingSeconds = nil
    }

    private func startListenCountdown(seconds: Int = 120) {
        listenCountdownTimer?.invalidate()
        listenCountdownDuration = max(1, seconds)
        listenDeadline = Date().addingTimeInterval(TimeInterval(listenCountdownDuration))
        listenRemainingSeconds = listenCountdownDuration

        let timer = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                guard self.isListening, let deadline = self.listenDeadline else {
                    self.stopListenCountdown()
                    return
                }
                let remaining = max(0, min(self.listenCountdownDuration, Int(ceil(deadline.timeIntervalSinceNow))))
                if self.listenRemainingSeconds != remaining {
                    self.listenRemainingSeconds = remaining
                    if case .manualListening = self.engineState {
                        self.engineState = .manualListening(remainingSeconds: remaining)
                    }
                }
                if remaining <= 0 {
                    self.listenCountdownTimer?.invalidate()
                    self.listenCountdownTimer = nil
                }
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        listenCountdownTimer = timer
    }

    private func stopListenCountdown() {
        listenCountdownTimer?.invalidate()
        listenCountdownTimer = nil
        listenDeadline = nil
        listenRemainingSeconds = nil
    }

    private func startCooldownCountdown(seconds: Int = 20) {
        cooldownCountdownTimer?.invalidate()
        cooldownCountdownDuration = max(1, seconds)
        cooldownDeadline = Date().addingTimeInterval(TimeInterval(cooldownCountdownDuration))
        cooldownRemainingSeconds = cooldownCountdownDuration

        let timer = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                guard self.isRunning, let deadline = self.cooldownDeadline else {
                    self.stopCooldownCountdown()
                    return
                }
                let remaining = max(0, min(self.cooldownCountdownDuration, Int(ceil(deadline.timeIntervalSinceNow))))
                if self.cooldownRemainingSeconds != remaining {
                    self.cooldownRemainingSeconds = remaining
                }
                if remaining <= 0 {
                    self.cooldownCountdownTimer?.invalidate()
                    self.cooldownCountdownTimer = nil
                }
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        cooldownCountdownTimer = timer
    }

    private func stopCooldownCountdown() {
        cooldownCountdownTimer?.invalidate()
        cooldownCountdownTimer = nil
        cooldownDeadline = nil
        cooldownRemainingSeconds = nil
    }

    private func settleActiveTimerLog(outcome: String = "") {
        guard let activeID = activeTimerLogID,
              let kind = activeTimerLogKind,
              let idx = logs.firstIndex(where: { $0.id == activeID }) else {
            activeTimerLogID = nil
            activeTimerLogKind = nil
            activeTimerLogTotal = 0
            return
        }
        let settled: String
        switch kind {
        case "preflight":
            settled = "[连接] 正在确认 PS5 在线状态"
        case "handshake":
            settled = outcome == "enhanced"
                ? "[握手] 已检测连接，完成码率协商"
                : "[握手] 正在协商码率，请在 Portal 点击连接"
        case "already_streaming":
            settled = "[提示] 检测到已有串流，断开重连后生效"
        case "timeout":
            settled = "[提示] 连接超时未完成协商"
        default:
            settled = logs[idx].text
        }
        let existing = logs[idx].text
        let replacement: String
        if debugModeEnabled, existing.hasPrefix("["), let closeIdx = existing.firstIndex(of: "]"), existing.index(after: closeIdx) < existing.endIndex {
            let prefix = String(existing[...closeIdx])
            replacement = prefix.contains(":") ? "\(prefix) \(settled)" : settled
        } else {
            replacement = settled
        }
        logs[idx] = PortalLogEntry(id: activeID, text: replacement)
        activeTimerLogID = nil
        activeTimerLogKind = nil
        activeTimerLogTotal = 0
    }

    private func appendTimedLog(kind: String, total: Int, text: String) {
        settleActiveTimerLog()
        appendLog(text)
        if let last = logs.last {
            activeTimerLogID = last.id
            activeTimerLogKind = kind
            activeTimerLogTotal = total
        }
    }

    // MARK: - 目录与资源自举

    public func bootstrapSupportDirectory() {
        let fm = FileManager.default
        let dir = supportDirectoryURL
        if !fm.fileExists(atPath: dir.path) {
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        if let bundleEngine = Bundle.main.resourceURL?.appendingPathComponent("portal_engine"),
           fm.fileExists(atPath: bundleEngine.path) {
            let dst = dir.appendingPathComponent("portal_engine")
            if !fm.fileExists(atPath: dst.path) || Self.shouldReplaceResource(src: bundleEngine, dst: dst) {
                try? fm.removeItem(at: dst)
                try? fm.copyItem(at: bundleEngine, to: dst)
            }
            try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: dst.path)
        }
        if let bundleManifest = Bundle.main.resourceURL?.appendingPathComponent("manifest.json"),
           fm.fileExists(atPath: bundleManifest.path) {
            let dst = manifestFileURL
            if !fm.fileExists(atPath: dst.path) || Self.shouldReplaceResource(src: bundleManifest, dst: dst) {
                try? fm.removeItem(at: dst)
                try? fm.copyItem(at: bundleManifest, to: dst)
            }
        } else if !fm.fileExists(atPath: manifestFileURL.path) {
            writeDefaultManifest()
        }
    }

    private static func shouldReplaceResource(src: URL, dst: URL) -> Bool {
        let fm = FileManager.default
        guard let srcAttr = try? fm.attributesOfItem(atPath: src.path),
              let dstAttr = try? fm.attributesOfItem(atPath: dst.path) else {
            return true
        }
        let srcSize = srcAttr[.size] as? NSNumber
        let dstSize = dstAttr[.size] as? NSNumber
        if srcSize != dstSize { return true }
        if let srcDate = srcAttr[.modificationDate] as? Date,
           let dstDate = dstAttr[.modificationDate] as? Date,
           abs(srcDate.timeIntervalSince(dstDate)) > 1.0 {
            return true
        }
        return false
    }

    private func writeDefaultManifest() {
        let json = """
        {
          "id": "com.rabbit.portal-high-bitrate",
          "name": "PS Portal 串流画质增强",
          "version": "\(AppEnvironmentInfo.version)",
          "installedCommitSHA": "4430daa",
          "installedCommitDate": "2026-10-21",
          "installedCommitMsg": "docs: add October 21 Raspberry Pi and mobile update",
          "author": "atameric",
          "license": "GPL-3.0",
          "repo": "https://github.com/atameric/ps5-portal-high-bitrate",
          "description": "在局域网握手阶段改写 PlayStation Portal 的 LaunchSpec 目标码率参数，支持 65 Mbps、100 Mbps、200 Mbps 档位，无需越狱或硬件改动。",
          "entry": "portal_engine"
        }
        """
        try? json.write(to: manifestFileURL, atomically: true, encoding: .utf8)
    }

    // MARK: - 属性与配置读取

    public func loadManifest() {
        guard let data = try? Data(contentsOf: manifestFileURL),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return
        }
        if let v = json["version"] as? String, !v.isEmpty { self.pluginVersion = v }
        if let a = json["author"] as? String, !a.isEmpty { self.pluginAuthor = a }
        if let r = json["repo"] as? String, !r.isEmpty { self.pluginRepo = r }
        if let sha = json["installedCommitSHA"] as? String, !sha.isEmpty { self.installedCommitSHA = sha }
        if let d = json["installedCommitDate"] as? String, !d.isEmpty { self.installedCommitDate = d }
        if let m = json["installedCommitMsg"] as? String, !m.isEmpty { self.installedCommitMsg = m }
    }

    public func loadConfig() {
        guard let data = try? Data(contentsOf: configFileURL),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return
        }
        if let modeRaw = json["relayMode"] as? String, let matchedMode = PortalRelayMode(rawValue: modeRaw) {
            self.relayMode = matchedMode
        }
        if let b = json["targetBitrate"] as? String,
           let matched = BitrateProfile.allCases.first(where: { $0.shortTag == b || $0.rawValue.contains(b) }) {
            self.targetBitrate = matched
        }
        let isManualInterface = (json["interfaceManualSelection"] as? Bool) ?? false
        if isManualInterface, let iface = json["interface"] as? String, !iface.isEmpty {
            self.selectedInterface = iface
            self.hasExplicitInterfaceConfig = true
        } else {
            self.hasExplicitInterfaceConfig = false
        }
        if let ps5 = json["ps5IP"] as? String, !ps5.isEmpty {
            self.ps5IP = ps5
            self.lastConfiguredPS5IP = ps5.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if let portal = json["portalIP"] as? String, !portal.isEmpty {
            self.portalIP = portal
            self.lastConfiguredPortalIP = portal.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if let mac = json["ps5MAC"] as? String, let norm = LanOuiDatabase.normalizeMAC(mac), norm.count == 17 {
            self.ps5MAC = norm
        }
        if let mac = json["portalMAC"] as? String, let norm = LanOuiDatabase.normalizeMAC(mac), norm.count == 17 {
            self.portalMAC = norm
        }
        if let gwMac = json["homeGatewayMAC"] as? String, let norm = LanOuiDatabase.normalizeMAC(gwMac), norm.count == 17 {
            self.homeGatewayMAC = norm
        }
        if let autoWatch = json["autoWatchEnabled"] as? Bool {
            self.autoWatchEnabled = autoWatch
        }
        if let debugMode = json["debugModeEnabled"] as? Bool {
            self.debugModeEnabled = debugMode
        }
        if let preventSleep = json["preventSleepInAutoWatch"] as? Bool {
            self.preventSleepInAutoWatch = preventSleep
        }
        if let modeRaw = json["sleepPreventMode"] as? String,
           let matchedSleepMode = PortalSleepPreventMode(rawValue: modeRaw) {
            self.sleepPreventMode = matchedSleepMode
        }
        if let sHour = json["scheduleStartHour"] as? Int {
            self.scheduleStartHour = ((sHour % 24) + 24) % 24
        }
        if let eHour = json["scheduleEndHour"] as? Int {
            self.scheduleEndHour = ((eHour % 24) + 24) % 24
        }
        if let timeoutH = json["idleTimeoutHours"] as? Int {
            self.idleTimeoutHours = max(1, min(24, timeoutH))
        }
        if let pCondRaw = json["powerCondition"] as? String,
           let matchedCond = PortalPowerCondition(rawValue: pCondRaw) {
            self.powerCondition = matchedCond
        }
        if let threshold = json["lowBatteryThreshold"] as? Int {
            self.lowBatteryThreshold = max(5, min(50, threshold))
        }
        if let clamshell = json["allowClamshellKeepAwake"] as? Bool {
            self.allowClamshellKeepAwake = clamshell
        }
        if let notif = json["notificationsEnabled"] as? Bool {
            self.notificationsEnabled = notif
        }
        if let adm = json["runWithAdmin"] as? Bool {
            self.runWithAdmin = adm
        }
    }

    public func saveConfig() {
        let curPS5 = ps5IP.trimmingCharacters(in: .whitespacesAndNewlines)
        let curPortal = portalIP.trimmingCharacters(in: .whitespacesAndNewlines)
        if !lastConfiguredPS5IP.isEmpty && curPS5 != lastConfiguredPS5IP {
            ps5MAC = ""
        }
        if !lastConfiguredPortalIP.isEmpty && curPortal != lastConfiguredPortalIP {
            portalMAC = ""
        }
        lastConfiguredPS5IP = curPS5
        lastConfiguredPortalIP = curPortal

        let dict: [String: Any] = [
            "relayMode": relayMode.rawValue,
            "targetBitrate": targetBitrate.shortTag,
            "interface": selectedInterface,
            "interfaceManualSelection": hasExplicitInterfaceConfig,
            "ps5IP": curPS5,
            "portalIP": curPortal,
            "ps5MAC": ps5MAC,
            "portalMAC": portalMAC,
            "homeGatewayMAC": homeGatewayMAC,
            "autoWatchEnabled": autoWatchEnabled,
            "debugModeEnabled": debugModeEnabled,
            "preventSleepInAutoWatch": preventSleepInAutoWatch,
            "sleepPreventMode": sleepPreventMode.rawValue,
            "scheduleStartHour": scheduleStartHour,
            "scheduleEndHour": scheduleEndHour,
            "idleTimeoutHours": idleTimeoutHours,
            "powerCondition": powerCondition.rawValue,
            "lowBatteryThreshold": lowBatteryThreshold,
            "allowClamshellKeepAwake": allowClamshellKeepAwake,
            "notificationsEnabled": notificationsEnabled,
            "runWithAdmin": runWithAdmin
        ]
        if let data = try? JSONSerialization.data(withJSONObject: dict, options: .prettyPrinted) {
            try? data.write(to: configFileURL)
        }
    }

    public func saveNetworkIPConfig() {
        let curPS5 = ps5IP.trimmingCharacters(in: .whitespacesAndNewlines)
        let curPortal = portalIP.trimmingCharacters(in: .whitespacesAndNewlines)
        ps5IP = curPS5
        portalIP = curPortal
        lastError = nil
        saveConfig()
        if engineState == .needsConfiguration, !curPS5.isEmpty, !curPortal.isEmpty {
            engineState = .idle
        }
        appendLog("[配置] 已保存设备 IP（PS5: \(curPS5.isEmpty ? "未填" : curPS5) / Portal: \(curPortal.isEmpty ? "未填" : curPortal)）。")
    }

    public func reloadPlugin() {
        stopRelay()
        bootstrapSupportDirectory()
        loadManifest()
        loadConfig()
        detectInterfaces()
        appendLog("[Portal-High-Bitrate] 插件配置与引擎组件已重新载入。")
    }

    public func openPluginFolder() {
        bootstrapSupportDirectory()
        NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: supportDirectoryURL.path)
    }

    // MARK: - 检查上游协议更新

    public func checkForPluginUpdates() {
        guard !isCheckingForUpdates else { return }
        isCheckingForUpdates = true
        updateStatusMessage = "正在连接 GitHub 比对版本..."
        appendLog("[更新] 正在连接 GitHub 比对上游协议...")

        let localSHA = self.installedCommitSHA
        let localDate = self.installedCommitDate

        Task.detached { [weak self] in
            var cloudSHA: String? = nil
            var cloudMsg: String = ""

            if let apiURL = URL(string: "https://api.github.com/repos/atameric/ps5-portal-high-bitrate/commits/main") {
                var request = URLRequest(url: apiURL)
                request.setValue("Portal-High-Bitrate-macOS-Agent", forHTTPHeaderField: "User-Agent")
                request.timeoutInterval = 7.0
                if let (data, response) = try? await URLSession.shared.data(for: request),
                   let http = response as? HTTPURLResponse, http.statusCode == 200,
                   let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let sha = json["sha"] as? String {
                    cloudSHA = String(sha.prefix(7))
                    if let commitObj = json["commit"] as? [String: Any],
                       let msg = commitObj["message"] as? String {
                        cloudMsg = msg.components(separatedBy: .newlines).first ?? ""
                    }
                }
            }

            let resolvedCloudSHA = cloudSHA
            let resolvedCloudMsg = cloudMsg

            await MainActor.run {
                guard let self else { return }
                self.isCheckingForUpdates = false

                if let sha = resolvedCloudSHA {
                    if sha.lowercased() == localSHA.lowercased() {
                        self.updateStatusMessage = "已是官方最新版本 (\(localSHA))"
                        self.appendLog("[更新] 本地已是最新协议基线 (\(localSHA) · \(localDate))")
                    } else {
                        self.updateStatusMessage = "上游有新提交 [\(sha)]"
                        self.appendLog("[更新] 检测到上游新提交 [\(sha)]: \(resolvedCloudMsg)")
                        self.appendLog("[说明] 为避免未经验证的代码修改网络行为，不在本地直接覆盖；协议变更经实机验证后随 Portal-High-Bitrate 版本发布。")
                    }
                } else {
                    self.updateStatusMessage = "本地版本 [\(localSHA)] 就绪"
                    self.appendLog("[更新] 无法连接 GitHub 远端，当前使用本地已验证版本 [\(localSHA)]。")
                }
            }
        }
    }

    // MARK: - 网络接口与设备扫描

    public func selectInterface(_ name: String) {
        selectedInterface = name
        hasExplicitInterfaceConfig = true
        saveConfig()
        restartAutoWatchIfIdle(reason: "已切换网卡至 \(name)")
    }

    public func setTargetBitrate(_ profile: BitrateProfile) {
        guard targetBitrate != profile else { return }
        targetBitrate = profile
        saveConfig()
        restartAutoWatchIfIdle(reason: "目标码率已切换为 \(profile.shortTag)")
    }

    private func restartAutoWatchIfIdle(reason: String) {
        guard autoWatchEnabled else { return }
        if case .autoWatching = engineState {
            pendingRestartTask?.cancel()
            stopRelay()
            pendingRestartTask = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(550))
                guard let self, !Task.isCancelled, self.autoWatchEnabled else { return }
                self.pendingRestartTask = nil
                self.ensureAutoWatchRunning(reason: reason)
            }
        }
    }

    private func isInterfaceSubnetCoveringTargets(_ ifaceName: String, ps5: String, portal: String) -> Bool {
        guard Self.isValidUnicastIPv4(ps5), Self.isValidUnicastIPv4(portal),
              let subnet = ActiveInterfaceInfo.ipv4SubnetInfo(for: ifaceName) else {
            return false
        }
        let ps5Val = PortalLanDiscovery.ipToComparable(ps5)
        let portalVal = PortalLanDiscovery.ipToComparable(portal)
        return ps5Val != 0 && portalVal != 0 &&
            (ps5Val & subnet.mask) == (subnet.ip & subnet.mask) &&
            (portalVal & subnet.mask) == (subnet.ip & subnet.mask)
    }

    public func detectInterfaces() {
        let (list, defaultIface) = ActiveInterfaceInfo.discoverActive()
        self.activeInterfaces = list.isEmpty
            ? [ActiveInterfaceInfo(name: defaultIface.isEmpty ? "en0" : defaultIface, ip: "", label: "未检测到活跃 IP")]
            : list

        let isSelectedActive = list.contains(where: { $0.name == selectedInterface })
        if !hasExplicitInterfaceConfig || !isSelectedActive {
            let trimmedPS5 = ps5IP.trimmingCharacters(in: .whitespacesAndNewlines)
            let trimmedPortal = portalIP.trimmingCharacters(in: .whitespacesAndNewlines)
            let matchingBoth = list.filter {
                isInterfaceSubnetCoveringTargets($0.name, ps5: trimmedPS5, portal: trimmedPortal)
            }
            if !matchingBoth.isEmpty {
                // 双网卡同时处于目标子网时优先有线以太网，降低无线抖动
                if let wired = matchingBoth.first(where: { $0.label != "无线局域网" }) {
                    selectedInterface = wired.name
                } else if let defMatch = matchingBoth.first(where: { $0.name == defaultIface }) {
                    selectedInterface = defMatch.name
                } else {
                    selectedInterface = matchingBoth[0].name
                }
            } else if !defaultIface.isEmpty && list.contains(where: { $0.name == defaultIface }) {
                selectedInterface = defaultIface
            } else if let firstActive = list.first {
                selectedInterface = firstActive.name
            } else {
                selectedInterface = defaultIface.isEmpty ? "en0" : defaultIface
            }
        }
    }

    nonisolated private static func collectPortalScanArpSnapshot(
        targetIface: String,
        activeIfaceNames: Set<String>,
        localIP: String,
        gatewayIP: String
    ) -> [String: (ip: String, mac: String, ifName: String)] {
        var rawEntries = PortalLanDiscovery.readArpTableViaKernelSysctl()
        if rawEntries.isEmpty {
            rawEntries = PortalLanDiscovery.readArpTableViaCli()
        }

        var arpByIP: [String: (ip: String, mac: String, ifName: String)] = [:]
        for entry in rawEntries {
            let ip = entry.ip
            let mac = LanOuiDatabase.normalizeMAC(entry.mac) ?? entry.mac.lowercased()
            let ifName = entry.ifName.isEmpty ? targetIface : entry.ifName

            guard !ip.isEmpty, ip.contains("."),
                  !entry.isLocal, ip != localIP, ip != "127.0.0.1", ip != gatewayIP,
                  !ip.hasSuffix(".255"), !ip.hasPrefix("224."), !ip.hasPrefix("239."),
                  ip != "255.255.255.255" else { continue }
            guard mac.count == 17,
                  mac != "00:00:00:00:00:00",
                  mac != "ff:ff:ff:ff:ff:ff" else { continue }
            if !entry.ifName.isEmpty && entry.ifName != targetIface && !activeIfaceNames.contains(entry.ifName) {
                continue
            }
            if let existing = arpByIP[ip], existing.ifName == targetIface && ifName != targetIface {
                continue
            }
            arpByIP[ip] = (ip: ip, mac: mac, ifName: ifName)
        }
        return arpByIP
    }

    private final class ProbeResultBox<T: Sendable>: @unchecked Sendable {
        private let lock = NSLock()
        private var storage: T

        init(_ initial: T) {
            self.storage = initial
        }

        func set(_ value: T) {
            lock.lock()
            storage = value
            lock.unlock()
        }

        func get() -> T {
            lock.lock()
            let copy = storage
            lock.unlock()
            return copy
        }
    }

    nonisolated private static func resolveGatewayMAC(gatewayIP: String, interfaceName: String) -> String? {
        guard !gatewayIP.isEmpty else { return nil }
        let entries = PortalLanDiscovery.readArpTableViaKernelSysctl()
        if let exact = entries.first(where: { $0.ip == gatewayIP && ($0.ifName.isEmpty || $0.ifName == interfaceName) }),
           let norm = LanOuiDatabase.normalizeMAC(exact.mac), norm.count == 17 {
            return norm
        }
        if let any = entries.first(where: { $0.ip == gatewayIP }),
           let norm = LanOuiDatabase.normalizeMAC(any.mac), norm.count == 17 {
            return norm
        }
        return nil
    }

    public func bindDiscoveredDevice(_ device: DiscoveredDevice, as roleOverride: SonyDeviceRole? = nil) {
        let role = roleOverride ?? device.role
        if let iface = device.interfaceName, !iface.isEmpty, iface != selectedInterface,
           activeInterfaces.contains(where: { $0.name == iface }) {
            selectInterface(iface)
            appendLog("[Portal-High-Bitrate] 已切换监听网卡至 \(iface)")
        }
        switch role {
        case .ps5Host:
            ps5IP = device.ip
            lastConfiguredPS5IP = device.ip.trimmingCharacters(in: .whitespacesAndNewlines)
            if let norm = LanOuiDatabase.normalizeMAC(device.mac), norm.count == 17 {
                ps5MAC = norm
            } else {
                ps5MAC = ""
            }
        case .portalClient:
            portalIP = device.ip
            lastConfiguredPortalIP = device.ip.trimmingCharacters(in: .whitespacesAndNewlines)
            if let norm = LanOuiDatabase.normalizeMAC(device.mac), norm.count == 17 {
                portalMAC = norm
            } else {
                portalMAC = ""
            }
        case .unknownSony, .other:
            break
        }
        let (gwIP, _) = ActiveInterfaceInfo.detectGatewayAndInterface()
        if let gwMAC = Self.resolveGatewayMAC(gatewayIP: gwIP, interfaceName: selectedInterface) {
            homeGatewayMAC = gwMAC
        }
        saveConfig()
        refreshConfigurationStateIfIdle()
        if autoWatchEnabled {
            if case .autoWatching = engineState {
                restartAutoWatchIfIdle(reason: "设备配置更新")
            } else if !isRunning {
                ensureAutoWatchRunning(reason: "设备配置更新")
            }
        }
    }

    public func scanLocalDevices() {
        guard !isScanningDevices else { return }
        if case .autoBursting = engineState {
            appendLog("[提示] 当前正在连接握手窗口内，请等待数秒后再执行扫描。")
            return
        }
        detectInterfaces()
        self.isScanningDevices = true
        self.appendLog("[Portal-High-Bitrate] 正在扫描局域网 PS5 / PS Portal 设备...")

        let targetIface = self.selectedInterface
        let localIP = self.selectedInterfaceInfo?.ip ?? ""
        let activeIfaceNames = Set(self.activeInterfaces.map(\.name))
        let (gatewayIP, _) = ActiveInterfaceInfo.detectGatewayAndInterface()
        let currentPS5 = self.ps5IP.trimmingCharacters(in: .whitespacesAndNewlines)
        let currentPortal = self.portalIP.trimmingCharacters(in: .whitespacesAndNewlines)

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let subnetInfo = ActiveInterfaceInfo.ipv4SubnetInfo(for: targetIface)
            let preArp = Self.collectPortalScanArpSnapshot(
                targetIface: targetIface,
                activeIfaceNames: activeIfaceNames,
                localIP: localIP,
                gatewayIP: gatewayIP
            )
            let discoveredExtraIPs = [currentPS5, currentPortal] + Array(preArp.keys)
            let (targetHosts, resolvedBroadcasts) = PortalLanDiscovery.resolveScanTargetHosts(
                interfaceName: targetIface,
                fallbackGatewayIP: gatewayIP,
                extraIPs: discoveredExtraIPs
            )
            var mutableBroadcasts = resolvedBroadcasts
            if let bcast = subnetInfo?.broadcast, !bcast.isEmpty, !mutableBroadcasts.contains(bcast) {
                mutableBroadcasts.append(bcast)
            }
            let broadcastTargets = mutableBroadcasts

            let priorityIPs = Array(Set([currentPS5, currentPortal].filter {
                !$0.isEmpty && $0 != localIP && $0 != gatewayIP && Self.isValidUnicastIPv4($0)
            }))

            if !priorityIPs.isEmpty {
                PortalLanDiscovery.probeHostsViaICMP(ips: priorityIPs, interfaceName: targetIface, batchSize: priorityIPs.count, batchDelayUs: 0)
                PortalLanDiscovery.probeHostsViaTCP(ips: priorityIPs, ports: [9295, 443, 80, 7000, 8008], interfaceName: targetIface, batchSize: priorityIPs.count, batchDelayUs: 10_000)
                PortalLanDiscovery.probeHostsViaUDP(ips: priorityIPs, ports: [5353, 9302], interfaceName: targetIface, batchSize: priorityIPs.count, batchDelayUs: 0)
            }

            if !targetHosts.isEmpty {
                PortalLanDiscovery.probeHostsViaUDP(ips: targetHosts, ports: [5353, 137], interfaceName: targetIface, batchSize: 32, batchDelayUs: 6_000)
                PortalLanDiscovery.probeHostsViaICMP(ips: targetHosts, interfaceName: targetIface, batchSize: 32, batchDelayUs: 6_000)
            }
            usleep(450_000)

            var arpByIP = Self.collectPortalScanArpSnapshot(
                targetIface: targetIface,
                activeIfaceNames: activeIfaceNames,
                localIP: localIP,
                gatewayIP: gatewayIP
            )

            let hasSavedPortalInArp = currentPortal.isEmpty || arpByIP[currentPortal] != nil
            let hasPortalCandidateInArp = arpByIP.values.contains {
                PortalLanDiscovery.isPortalOUI($0.mac) ||
                PortalLanDiscovery.isSonyInteractiveOUI($0.mac)
            }
            if !hasSavedPortalInArp || !hasPortalCandidateInArp {
                let missingPriority = priorityIPs.filter { arpByIP[$0] == nil }
                let missingHosts = targetHosts.filter { arpByIP[$0] == nil }
                let wakeupIPs = Array(Set(missingPriority + missingHosts))
                if !wakeupIPs.isEmpty {
                    DispatchQueue.main.async {
                        self?.appendLog("[Portal-High-Bitrate] 正在二次探测休眠中的无线设备...")
                    }
                    PortalLanDiscovery.probeHostsViaICMP(ips: wakeupIPs, interfaceName: targetIface, batchSize: 32, batchDelayUs: 7_000)
                    PortalLanDiscovery.probeHostsViaTCP(ips: wakeupIPs, ports: [9295, 443], interfaceName: targetIface, batchSize: 32, batchDelayUs: 8_000)
                    usleep(550_000)
                    let refreshed = Self.collectPortalScanArpSnapshot(
                        targetIface: targetIface,
                        activeIfaceNames: activeIfaceNames,
                        localIP: localIP,
                        gatewayIP: gatewayIP
                    )
                    for (ip, item) in refreshed where arpByIP[ip] == nil {
                        arpByIP[ip] = item
                    }
                }
            }

            DispatchQueue.main.async {
                self?.appendLog("[Portal-High-Bitrate] 正在通过 DDP (9302) + TCP 9295 与多协议特征识别 Sony 设备...")
            }

            let targetIfaceARPIPs = arpByIP.values.filter { $0.ifName == targetIface }.map(\.ip)
            let ddpTargets = Array(Set(targetIfaceARPIPs + priorityIPs))
            let reportTargets = Array(arpByIP.keys)

            let ddpBox = ProbeResultBox<[String: PlayStationDDPInfo]>([:])
            let reportBox = ProbeResultBox<[String: LanPeerSelfReport]>([:])
            let tcp9295Box = ProbeResultBox<Set<String>>([])
            let tcp7000Box = ProbeResultBox<Set<String>>([])
            let tcp8008Box = ProbeResultBox<Set<String>>([])
            let probeGroup = DispatchGroup()

            probeGroup.enter()
            DispatchQueue.global(qos: .userInitiated).async {
                let map = PortalLanDiscovery.probePlayStationDDP(
                    targetIPs: ddpTargets,
                    broadcastIPs: broadcastTargets,
                    interfaceName: targetIface,
                    timeoutMs: 680
                )
                ddpBox.set(map)
                probeGroup.leave()
            }

            if !reportTargets.isEmpty {
                probeGroup.enter()
                DispatchQueue.global(qos: .userInitiated).async {
                    let reports = PortalLanDiscovery.probePeerSelfReports(
                        targetIPs: reportTargets,
                        gatewayIP: gatewayIP,
                        localIP: localIP,
                        interfaceName: targetIface,
                        timeoutMs: 450
                    )
                    reportBox.set(reports)
                    probeGroup.leave()
                }

                probeGroup.enter()
                DispatchQueue.global(qos: .userInitiated).async {
                    let open = PortalLanDiscovery.probeHostsViaTCPWithResults(
                        ips: targetIfaceARPIPs.isEmpty ? reportTargets : targetIfaceARPIPs,
                        port: 9295,
                        interfaceName: targetIface,
                        timeoutMs: 320
                    )
                    tcp9295Box.set(open)
                    probeGroup.leave()
                }

                probeGroup.enter()
                DispatchQueue.global(qos: .userInitiated).async {
                    let open = PortalLanDiscovery.probeHostsViaTCPWithResults(
                        ips: targetIfaceARPIPs.isEmpty ? reportTargets : targetIfaceARPIPs,
                        port: 7000,
                        interfaceName: targetIface,
                        timeoutMs: 220
                    )
                    tcp7000Box.set(open)
                    probeGroup.leave()
                }

                probeGroup.enter()
                DispatchQueue.global(qos: .userInitiated).async {
                    let open = PortalLanDiscovery.probeHostsViaTCPWithResults(
                        ips: targetIfaceARPIPs.isEmpty ? reportTargets : targetIfaceARPIPs,
                        port: 8008,
                        interfaceName: targetIface,
                        timeoutMs: 220
                    )
                    tcp8008Box.set(open)
                    probeGroup.leave()
                }
            }

            _ = probeGroup.wait(timeout: .now() + .milliseconds(780))
            let ddpMap = ddpBox.get()
            let selfReports = reportBox.get()
            let tcp9295Open = tcp9295Box.get()
            let tcp7000Open = tcp7000Box.get()
            let tcp8008Open = tcp8008Box.get()

            var results: [DiscoveredDevice] = []
            for entry in arpByIP.values {
                let ip = entry.ip
                let mac = entry.mac
                let ddp = ddpMap[ip]
                let report = selfReports[ip]
                let isSonyOUI = PortalLanDiscovery.isSonyOUI(mac)
                let isPortalOUI = PortalLanDiscovery.isPortalOUI(mac)
                let isSIEOUI = PortalLanDiscovery.isSonyInteractiveOUI(mac)
                let isLocalAdminMAC = LanOuiDatabase.isLocallyAdministeredMAC(mac)
                let hasTCP9295 = tcp9295Open.contains(ip)
                let isSmartTVPort = tcp7000Open.contains(ip) || tcp8008Open.contains(ip)

                let selfReportName = [report?.friendlyName, report?.model, report?.hostname]
                    .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .first(where: { !$0.isEmpty })
                let combinedText = [report?.friendlyName, report?.model, report?.hostname, report?.manufacturer]
                    .compactMap { $0?.lowercased() }
                    .joined(separator: " ")

                let isNonHandheldSonyDevice = !combinedText.contains("portal") && (
                    PortalLanDiscovery.isNonHandheldSonyText(combinedText) ||
                    combinedText.contains("speaker") ||
                    combinedText.contains("srs-") ||
                    combinedText.contains("vpl-") ||
                    (combinedText.contains("tv") && !combinedText.contains("ps")) ||
                    isSmartTVPort
                )

                var ps5Score = 0
                var ps5Reasons: [String] = []
                if ddp != nil { ps5Score += 85; ps5Reasons.append("DDP 9302") }
                if hasTCP9295 { ps5Score += 25; ps5Reasons.append("TCP 9295") }
                if isSIEOUI && (ddp != nil || hasTCP9295) { ps5Score += 10; ps5Reasons.append("SIE 硬件段") }
                if isNonHandheldSonyDevice { ps5Score -= 90 }

                var portalScore = 0
                var portalReasons: [String] = []
                if isPortalOUI { portalScore += 55; portalReasons.append("Portal OUI") }
                if combinedText.contains("portal") { portalScore += 45; portalReasons.append("主机名匹配") }
                if isSIEOUI && ddp == nil && !hasTCP9295 && !isPortalOUI { portalScore += 30; portalReasons.append("SIE 硬件段") }
                if !currentPortal.isEmpty && ip == currentPortal && (isSonyOUI || isLocalAdminMAC) {
                    portalScore += 30
                    portalReasons.append("历史 IP 吻合")
                }
                if isNonHandheldSonyDevice { portalScore -= 90 }
                if ddp != nil || hasTCP9295 { portalScore = 0 }

                let role: SonyDeviceRole
                let label: String
                let resolvedHostName: String?
                let isSony: Bool
                let confidence: Int
                let reasons: [String]

                if ddp != nil || (hasTCP9295 && !isNonHandheldSonyDevice) {
                    role = .ps5Host
                    resolvedHostName = (ddp?.hostName.isEmpty == false ? ddp?.hostName : nil) ?? selfReportName
                    if let ddp {
                        label = ddp.hostName.isEmpty ? ddp.hostType : "\(ddp.hostType) (\(ddp.hostName))"
                    } else {
                        label = resolvedHostName.map { "PS5 主机 (\($0))" } ?? "PS5 主机 (Remote Play 9295)"
                    }
                    isSony = true
                    confidence = min(100, max(10, ps5Score))
                    reasons = ps5Reasons
                } else if !isNonHandheldSonyDevice && portalScore >= 40 {
                    role = .portalClient
                    resolvedHostName = selfReportName
                    if let selfReportName, !selfReportName.lowercased().contains("portal") {
                        label = "PS Portal (\(selfReportName))"
                    } else if let selfReportName {
                        label = selfReportName
                    } else if isPortalOUI {
                        label = "PS Portal"
                    } else if isSIEOUI {
                        label = "PS Portal 候选 (SIE 硬件)"
                    } else {
                        label = "PS Portal 候选"
                    }
                    isSony = true
                    confidence = min(100, max(10, portalScore))
                    reasons = portalReasons
                } else if isSonyOUI {
                    role = .unknownSony
                    resolvedHostName = selfReportName
                    label = selfReportName.map { "Sony \($0)" } ?? "Sony 影音/PlayStation 设备"
                    isSony = true
                    confidence = isNonHandheldSonyDevice ? 10 : 30
                    reasons = isNonHandheldSonyDevice ? ["已排除非掌机外设"] : ["Sony OUI"]
                } else {
                    role = .other
                    resolvedHostName = selfReportName
                    label = selfReportName ?? LanOuiDatabase.shared.lookup(mac)?.displayName ?? "局域网终端"
                    isSony = false
                    confidence = 15
                    reasons = []
                }

                var finalReasons = reasons
                if entry.ifName != targetIface {
                    finalReasons.append("位于网卡 \(entry.ifName)")
                }

                results.append(DiscoveredDevice(
                    id: "\(ip)-\(mac)",
                    ip: ip,
                    mac: mac,
                    isLikelySony: isSony,
                    role: role,
                    hostName: resolvedHostName,
                    label: label,
                    confidence: confidence,
                    matchReasons: finalReasons,
                    interfaceName: entry.ifName
                ))
            }

            for (ip, ddp) in ddpMap where arpByIP[ip] == nil {
                results.append(DiscoveredDevice(
                    id: "\(ip)-ddp",
                    ip: ip,
                    mac: "",
                    isLikelySony: true,
                    role: .ps5Host,
                    hostName: ddp.hostName,
                    label: ddp.hostName.isEmpty ? ddp.hostType : "\(ddp.hostType) (\(ddp.hostName))",
                    confidence: 85,
                    matchReasons: ["DDP 9302"],
                    interfaceName: targetIface
                ))
            }

            results.sort { a, b in
                let rank: (SonyDeviceRole) -> Int = { role in
                    switch role {
                    case .ps5Host: return 0
                    case .portalClient: return 1
                    case .unknownSony: return 2
                    case .other: return 3
                    }
                }
                if rank(a.role) != rank(b.role) {
                    return rank(a.role) < rank(b.role)
                }
                if a.confidence != b.confidence {
                    return a.confidence > b.confidence
                }
                let ip1 = PortalLanDiscovery.ipToComparable(a.ip)
                let ip2 = PortalLanDiscovery.ipToComparable(b.ip)
                if ip1 != ip2 { return ip1 < ip2 }
                return a.ip < b.ip
            }

            let sonyResults = results.filter(\.isLikelySony)
            let hasDetectedPortal = sonyResults.contains { $0.role == .portalClient }
            let detectedPS5IP = sonyResults.first(where: { $0.role == .ps5Host })?.ip
            var exposedResults = sonyResults
            if !hasDetectedPortal {
                let fallbackCandidates = results.filter {
                    $0.role == .other &&
                    $0.ip != detectedPS5IP &&
                    ($0.interfaceName == nil || $0.interfaceName == targetIface) &&
                    !PortalLanDiscovery.isNonHandheldSonyText($0.label)
                }.prefix(6)
                exposedResults.append(contentsOf: fallbackCandidates)
            }
            let gwMACSnapshot = Self.resolveGatewayMAC(gatewayIP: gatewayIP, interfaceName: targetIface)

            DispatchQueue.main.async {
                guard let self = self else { return }
                self.discoveredDevices = exposedResults
                self.isScanningDevices = false
                if let gwMACSnapshot, !gwMACSnapshot.isEmpty,
                   (sonyResults.contains(where: { $0.role == .ps5Host }) || !self.homeGatewayMAC.isEmpty) {
                    self.homeGatewayMAC = gwMACSnapshot
                }

                let sameIfacePS5 = sonyResults.filter { $0.role == .ps5Host && ($0.interfaceName == nil || $0.interfaceName == targetIface) }
                let ps5Dev = sameIfacePS5.first ?? sonyResults.first(where: { $0.role == .ps5Host })

                let sameIfacePortals = sonyResults.filter {
                    $0.role == .portalClient &&
                    $0.ip != ps5Dev?.ip &&
                    ($0.interfaceName == nil || $0.interfaceName == targetIface)
                }
                let bestPortal = sameIfacePortals.first(where: { $0.confidence >= 60 })
                    ?? sonyResults.first(where: { $0.role == .portalClient && $0.ip != ps5Dev?.ip && $0.confidence >= 60 })

                if let ps5 = ps5Dev, ps5.confidence >= 60 {
                    let reasonsTag = ps5.matchReasons.isEmpty ? "" : " [\(ps5.matchReasons.joined(separator: "·"))]"
                    self.appendLog("[识别] PS5 -> \(ps5.ip)\(reasonsTag)")
                    let curPS5 = self.ps5IP.trimmingCharacters(in: .whitespacesAndNewlines)
                    if curPS5.isEmpty {
                        self.ps5IP = ps5.ip
                        self.lastConfiguredPS5IP = ps5.ip
                        if let norm = LanOuiDatabase.normalizeMAC(ps5.mac), norm.count == 17 {
                            self.ps5MAC = norm
                        }
                    } else if ps5.ip == curPS5, self.ps5MAC.isEmpty,
                              let norm = LanOuiDatabase.normalizeMAC(ps5.mac), norm.count == 17 {
                        self.ps5MAC = norm
                    } else if ps5.ip != curPS5 {
                        self.appendLog("[提示] 发现同网段 PS5 (\(ps5.ip))，已保留当前配置 \(curPS5)（点击上方设备列表可切换）。")
                    }
                }

                if let portal = bestPortal {
                    let reasonsTag = portal.matchReasons.isEmpty ? "" : " [\(portal.matchReasons.joined(separator: "·"))]"
                    self.appendLog("[识别] Portal -> \(portal.ip) (\(portal.label)\(reasonsTag))")
                    let curPortal = self.portalIP.trimmingCharacters(in: .whitespacesAndNewlines)
                    if curPortal.isEmpty && portal.ip != self.ps5IP.trimmingCharacters(in: .whitespacesAndNewlines) {
                        self.portalIP = portal.ip
                        self.lastConfiguredPortalIP = portal.ip
                        if let norm = LanOuiDatabase.normalizeMAC(portal.mac), norm.count == 17 {
                            self.portalMAC = norm
                        }
                    } else if portal.ip == curPortal, self.portalMAC.isEmpty,
                              let norm = LanOuiDatabase.normalizeMAC(portal.mac), norm.count == 17 {
                        self.portalMAC = norm
                    } else if portal.ip != curPortal {
                        self.appendLog("[提示] 发现同网段 Portal (\(portal.ip))，已保留当前配置 \(curPortal)（点击上方设备列表可切换）。")
                    }
                } else if let candidate = sonyResults.first(where: { $0.role == .portalClient && $0.ip != ps5Dev?.ip }) {
                    self.appendLog("[提示] 发现候选 Portal 设备 \(candidate.ip)，请在上方设备列表确认后点击填入。")
                } else if !exposedResults.filter({ $0.role == .other }).isEmpty {
                    self.appendLog("[提示] 未自动识别到已知批次 Portal OUI，已列出同网段活跃终端供手动选择。")
                }

                self.saveConfig()
                self.refreshConfigurationStateIfIdle()
                if sonyResults.isEmpty {
                    self.appendLog("[Portal-High-Bitrate] 扫描完成，未发现 Sony / PlayStation 设备。")
                } else {
                    self.appendLog("[Portal-High-Bitrate] 扫描完成，共发现 \(sonyResults.count) 台 Sony 设备。")
                }
            }
        }
    }

    nonisolated private static func shellSingleQuoted(_ s: String) -> String {
        "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    nonisolated private static func appleScriptEscaped(_ s: String) -> String {
        s.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
    }

    nonisolated private static func isValidUnicastIPv4(_ ip: String) -> Bool {
        var addr = in_addr()
        guard inet_pton(AF_INET, ip, &addr) == 1 else { return false }
        let hostOrder = UInt32(bigEndian: addr.s_addr)
        let firstOctet = (hostOrder >> 24) & 0xFF
        if firstOctet == 0 || firstOctet == 127 || firstOctet >= 224 { return false }
        if (hostOrder & 0xFFFF0000) == 0xA9FE0000 { return false }
        return true
    }

    // MARK: - 插件运行控制

    private func refreshConfigurationStateIfIdle() {
        let hasIPs = !ps5IP.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
                     !portalIP.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        switch engineState {
        case .idle, .needsConfiguration, .deviceOffline:
            transition(to: hasIPs ? .idle : .needsConfiguration)
        case .error:
            if hasIPs { transition(to: .idle) }
        default:
            break
        }
    }

    public func setAutoWatchEnabled(_ enabled: Bool) {
        autoWatchEnabled = enabled
        lastPortalActivityAt = Date()
        saveConfig()
        if enabled {
            startSleepPolicyTimerIfNeeded()
            ensureAutoWatchRunning(reason: "开启自动模式")
        } else {
            wakeRecoveryTask?.cancel()
            wakeRecoveryTask = nil
            pendingRestartTask?.cancel()
            pendingRestartTask = nil
            gatewayVerifyTask?.cancel()
            gatewayVerifyTask = nil
            macMismatchTask?.cancel()
            macMismatchTask = nil
            stopSleepPolicyTimer()
            releaseSleepAssertion()
            setClamshellKeepAwakeDesired(false)
            appendLog("[自动] 已关闭自动监听。")
            if isRunning || isStopping {
                stopRelay()
            } else {
                refreshConfigurationStateIfIdle()
            }
        }
        evaluateSleepPrevention(logTransition: true)
    }

    public func setPreventSleepInAutoWatch(_ enabled: Bool) {
        preventSleepInAutoWatch = enabled
        lastPortalActivityAt = Date()
        saveConfig()
        startSleepPolicyTimerIfNeeded()
        evaluateSleepPrevention(logTransition: true)
    }

    public func setSleepPreventMode(_ mode: PortalSleepPreventMode) {
        sleepPreventMode = mode
        lastPortalActivityAt = Date()
        saveConfig()
        startSleepPolicyTimerIfNeeded()
        evaluateSleepPrevention(logTransition: true)
    }

    public func setScheduleHours(start: Int, end: Int) {
        scheduleStartHour = ((start % 24) + 24) % 24
        scheduleEndHour = ((end % 24) + 24) % 24
        saveConfig()
        evaluateSleepPrevention(logTransition: true)
    }

    public func setIdleTimeoutHours(_ hours: Int) {
        idleTimeoutHours = max(1, min(24, hours))
        lastPortalActivityAt = Date()
        saveConfig()
        evaluateSleepPrevention(logTransition: true)
    }

    public func setPowerCondition(_ condition: PortalPowerCondition) {
        powerCondition = condition
        saveConfig()
        evaluateSleepPrevention(logTransition: true)
    }

    public func setLowBatteryThreshold(_ threshold: Int) {
        lowBatteryThreshold = max(5, min(50, threshold))
        saveConfig()
        evaluateSleepPrevention(logTransition: true)
    }

    public func setAllowClamshellKeepAwake(_ allowed: Bool) {
        allowClamshellKeepAwake = allowed
        saveConfig()
        evaluateSleepPrevention(logTransition: true)
    }

    public func setDebugModeEnabled(_ enabled: Bool) {
        debugModeEnabled = enabled
        saveConfig()
        appendLog(enabled
            ? "[DEBUG] 已开启详细抓包日志（同步写入 ~/Library/Logs/Portal-High-Bitrate/psportal.log）"
            : "[Portal-High-Bitrate] 已关闭 Debug 日志")
        if isRunning && autoWatchEnabled {
            stopRelay()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
                guard let self, self.autoWatchEnabled else { return }
                self.ensureAutoWatchRunning(reason: "应用 Debug 日志开关配置")
            }
        } else if isRunning {
            appendLog("[提示] 当前手动会话运行中，重新启动后生效 Debug 抓包日志。")
        }
    }

    public func openDebugLogFile() {
        let path = logFilePath
        if !FileManager.default.fileExists(atPath: path) {
            let content = logs.map(\.text).joined(separator: "\n") + "\n"
            try? content.write(toFile: path, atomically: true, encoding: .utf8)
        }
        NSWorkspace.shared.selectFile(path, inFileViewerRootedAtPath: (path as NSString).deletingLastPathComponent)
    }

    public func ensureAutoWatchRunning(reason: String) {
        guard autoWatchEnabled else { return }
        guard !isStopping else { return }
        if case .autoWatching = engineState { return }
        if case .autoBursting = engineState { return }
        if case .enhancingActive = engineState { return }
        if case .starting = engineState { return }
        if case .authorizing = engineState { return }

        detectInterfaces()
        let trimmedPS5 = ps5IP.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedPortal = portalIP.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedPS5.isEmpty, !trimmedPortal.isEmpty,
              Self.isValidUnicastIPv4(trimmedPS5), Self.isValidUnicastIPv4(trimmedPortal),
              trimmedPS5 != trimmedPortal else {
            transition(to: .needsConfiguration)
            appendLog("[自动] 请先配置 PS5 与 Portal IP 后再开启自动模式（\(reason)）。")
            return
        }
        guard isPS5OnDirectLAN() else {
            transition(to: .suspendedOutOfLAN)
            appendLog("[自动] 当前网络与目标设备不在同一子网，自动监听已暂停。")
            return
        }

        let (gwIP, _) = ActiveInterfaceInfo.detectGatewayAndInterface()
        let curGwMAC = Self.resolveGatewayMAC(gatewayIP: gwIP, interfaceName: selectedInterface) ?? ""
        if !homeGatewayMAC.isEmpty && !curGwMAC.isEmpty && curGwMAC != homeGatewayMAC {
            verifyHomeNetworkThenLaunch(reason: reason, newGatewayMAC: curGwMAC)
            return
        }
        if homeGatewayMAC.isEmpty && !curGwMAC.isEmpty {
            homeGatewayMAC = curGwMAC
            saveConfig()
        }

        suspendedBySleep = false
        lastPortalActivityAt = Date()
        startSleepPolicyTimerIfNeeded()
        launchRelay(watchMode: true, triggerReason: reason)
    }

    private func verifyHomeNetworkThenLaunch(reason: String, newGatewayMAC: String) {
        gatewayVerifyTask?.cancel()
        let iface = selectedInterface
        let targetPS5 = ps5IP.trimmingCharacters(in: .whitespacesAndNewlines)
        let boundMAC = ps5MAC.trimmingCharacters(in: .whitespacesAndNewlines)

        gatewayVerifyTask = Task.detached(priority: .userInitiated) { [weak self] in
            let ddp = PortalLanDiscovery.probePlayStationDDP(
                targetIPs: targetPS5.isEmpty ? [] : [targetPS5],
                broadcastIPs: [],
                interfaceName: iface,
                timeoutMs: 420
            )
            var verifiedHome = (ddp[targetPS5] != nil)
            if !verifiedHome && !targetPS5.isEmpty && !boundMAC.isEmpty {
                PortalLanDiscovery.probeHostsViaICMP(ips: [targetPS5], interfaceName: iface, batchSize: 1, batchDelayUs: 0)
                try? await Task.sleep(for: .milliseconds(300))
                let arpNow = Self.collectPortalScanArpSnapshot(targetIface: iface, activeIfaceNames: [iface], localIP: "", gatewayIP: "")
                if let macNow = arpNow[targetPS5]?.mac, macNow.lowercased() == boundMAC.lowercased() {
                    verifiedHome = true
                }
            }

            await MainActor.run { [weak self] in
                guard let self, !Task.isCancelled else { return }
                self.gatewayVerifyTask = nil
                guard self.autoWatchEnabled else { return }
                if verifiedHome {
                    self.homeGatewayMAC = newGatewayMAC
                    self.saveConfig()
                    self.suspendedBySleep = false
                    self.lastPortalActivityAt = Date()
                    self.startSleepPolicyTimerIfNeeded()
                    self.launchRelay(watchMode: true, triggerReason: reason)
                } else {
                    self.transition(to: .suspendedOutOfLAN)
                    self.appendLog("[自动] 检测到当前网络网关已变化且未发现已绑定的 PS5，已暂停自动监听以避免外部网络误触发。")
                }
            }
        }
    }

    private func suspendAutoWatchForOutOfLAN(reason: String) {
        guard autoWatchEnabled else { return }
        streamPresenceTask?.cancel()
        streamPresenceTask = nil
        gatewayVerifyTask?.cancel()
        gatewayVerifyTask = nil
        releaseSleepAssertion()
        setClamshellKeepAwakeDesired(false)
        if case .suspendedOutOfLAN = engineState { return }
        appendLog("[自动] \(reason)，自动监听已暂停并恢复直连。")
        if isRunning {
            terminateCurrentEngineProcess(transitionTo: .suspendedOutOfLAN)
        } else {
            transition(to: .suspendedOutOfLAN)
        }
    }

    public func handleWillSleep() {
        suspendedBySleep = autoWatchEnabled
        wakeRecoveryTask?.cancel()
        wakeRecoveryTask = nil
        pendingRestartTask?.cancel()
        pendingRestartTask = nil
        gatewayVerifyTask?.cancel()
        gatewayVerifyTask = nil
        macMismatchTask?.cancel()
        macMismatchTask = nil
        streamPresenceTask?.cancel()
        streamPresenceTask = nil
        stopSleepPolicyTimer()
        releaseSleepAssertion()
        setClamshellKeepAwakeDesired(false)
        if isRunning || isListening || isStreamActive {
            stopRelay()
        }
    }

    public func resumeFromWake() {
        let shouldResume = autoWatchEnabled || suspendedBySleep
        suspendedBySleep = false
        guard shouldResume else { return }
        lastPortalActivityAt = Date()
        startSleepPolicyTimerIfNeeded()

        wakeRecoveryTask?.cancel()
        wakeRecoveryTask = Task { @MainActor [weak self] in
            let delays: [Double] = [1.0, 2.0, 3.0, 4.0, 5.0, 5.0]
            for (idx, delay) in delays.enumerated() {
                try? await Task.sleep(for: .seconds(delay))
                guard let self, !Task.isCancelled else { return }
                guard self.autoWatchEnabled else { return }
                if self.isSystemAsleep {
                    return
                }
                if self.isRunning {
                    self.evaluateSleepPrevention(logTransition: false)
                    return
                }
                self.detectInterfaces()
                if self.isPS5OnDirectLAN() {
                    self.appendLog("[自动] 局域网链路已就绪（第 \(idx + 1) 次检查），正在恢复自动监听。")
                    self.wakeRecoveryTask = nil
                    self.ensureAutoWatchRunning(reason: "Mac 唤醒恢复")
                    return
                } else if idx == 0 {
                    self.appendLog("[自动] Mac 已唤醒，等待网卡获取局域网地址...")
                }
            }
            guard let self, !Task.isCancelled, self.autoWatchEnabled else { return }
            self.wakeRecoveryTask = nil
            if !self.isRunning && !self.isPS5OnDirectLAN() {
                self.transition(to: .suspendedOutOfLAN)
                self.appendLog("[自动] 唤醒后未接入目标局域网，已暂停并等待网络切换自动恢复。")
            }
        }
    }

    public func endEnhancementSession(reason: String = "串流已结束，返回自动待命") {
        streamPresenceTask?.cancel()
        streamPresenceTask = nil
        consecutivePortalMisses = 0
        if autoWatchEnabled && relayProcess?.isRunning == true {
            transition(to: .autoWatching)
            appendLog("[自动] \(reason)")
        } else if autoWatchEnabled {
            transition(to: .idle)
            ensureAutoWatchRunning(reason: reason)
        } else {
            transition(to: (ps5IP.isEmpty || portalIP.isEmpty) ? .needsConfiguration : .idle)
            appendLog("[Portal-High-Bitrate] \(reason)")
        }
    }

    public func startRelay() {
        launchRelay(watchMode: false, triggerReason: "用户手动启动")
    }

    private func launchRelay(watchMode: Bool, triggerReason: String) {
        guard !isRunning && !isStopping else { return }
        bootstrapSupportDirectory()

        let trimmedPS5 = ps5IP.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedPortal = portalIP.trimmingCharacters(in: .whitespacesAndNewlines)
        ps5IP = trimmedPS5
        portalIP = trimmedPortal

        guard !trimmedPS5.isEmpty, !trimmedPortal.isEmpty else {
            lastError = "请先填写 PS5 IP 与 PS Portal IP（可点击「扫描局域网设备」快速识别并填入）。"
            transition(to: .needsConfiguration)
            appendLog("[错误] \(lastError!)")
            return
        }
        guard Self.isValidUnicastIPv4(trimmedPS5), Self.isValidUnicastIPv4(trimmedPortal) else {
            lastError = "请输入合法的局域网 IPv4 地址（例如 192.168.x.x）。"
            transition(to: .error(lastError!))
            appendLog("[错误] \(lastError!)")
            return
        }
        guard trimmedPS5 != trimmedPortal else {
            lastError = "PS5 IP 与 PS Portal IP 不能相同（\(trimmedPS5)）。"
            transition(to: .error(lastError!))
            appendLog("[错误] \(lastError!)")
            return
        }
        saveConfig()

        let engine = engineFileURL.path
        guard FileManager.default.isExecutableFile(atPath: engine) else {
            lastError = "未找到插件原生中继引擎: portal_engine"
            transition(to: .error(lastError!))
            appendLog("[错误] \(lastError!)")
            return
        }

        resetWorkItem?.cancel()
        resetWorkItem = nil
        streamPresenceTask?.cancel()
        streamPresenceTask = nil
        stopPreflightCountdown()
        stopListenCountdown()
        stopCooldownCountdown()
        settleActiveTimerLog()
        consecutivePortalMisses = 0
        relaySessionID &+= 1
        let currentSession = relaySessionID

        lastError = nil
        logLineBuffer.removeAll()
        transition(to: .starting)

        let modeLabel = watchMode ? "直连模式" : relayMode.shortLabel
        appendLog("[启动] 网卡 \(selectedInterface) · \(modeLabel) · 目标码率 \(targetBitrate.shortTag)")
        appendLog("[设备] PS5 \(ps5IP) · Portal \(portalIP)")

        if runWithAdmin {
            startPrivilegedRelay(engine: engine, sessionID: currentSession, watchMode: watchMode)
        } else {
            startStandardRelay(engine: engine, sessionID: currentSession, watchMode: watchMode)
        }
    }

    nonisolated private static func isPrivilegedEngineReady(stagedPath: String) -> Bool {
        let fm = FileManager.default
        guard let dirAttr = try? fm.attributesOfItem(atPath: privilegedEngineDirectory),
              let dirType = dirAttr[.type] as? FileAttributeType,
              dirType == .typeDirectory,
              let dirOwner = (dirAttr[.ownerAccountID] as? NSNumber)?.uint32Value,
              dirOwner == 0,
              let dirPerm = (dirAttr[.posixPermissions] as? NSNumber)?.intValue,
              (dirPerm & 0o022) == 0 else {
            return false
        }
        guard fm.isExecutableFile(atPath: privilegedEnginePath),
              let privAttr = try? fm.attributesOfItem(atPath: privilegedEnginePath),
              let privType = privAttr[.type] as? FileAttributeType,
              privType == .typeRegular,
              let privOwner = (privAttr[.ownerAccountID] as? NSNumber)?.uint32Value,
              privOwner == 0,
              let privPerm = (privAttr[.posixPermissions] as? NSNumber)?.intValue,
              (privPerm & 0o022) == 0 else {
            return false
        }
        if let stagedData = try? Data(contentsOf: URL(fileURLWithPath: stagedPath)),
           let privData = try? Data(contentsOf: URL(fileURLWithPath: privilegedEnginePath)),
           stagedData != privData {
            return false
        }
        return true
    }

    nonisolated private static func checkPasswordlessSudo() -> Bool {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/sudo")
        proc.arguments = ["-n", privilegedEnginePath, "--check-privilege"]
        proc.standardOutput = FileHandle.nullDevice
        proc.standardError = FileHandle.nullDevice
        guard (try? proc.run()) != nil else { return false }
        proc.waitUntilExit()
        return proc.terminationStatus == 0
    }

    private func buildEngineArguments(watchMode: Bool) -> [String] {
        var args = [
            "--interface", selectedInterface,
            "--bitrate", targetBitrate.shortTag,
            "--mode", watchMode ? "oneway" : relayMode.rawValue,
            "--parent-pid", String(ProcessInfo.processInfo.processIdentifier)
        ]
        if !ps5IP.isEmpty { args.append(contentsOf: ["--ps5", ps5IP]) }
        if !portalIP.isEmpty { args.append(contentsOf: ["--portal", portalIP]) }
        if ps5MAC.count == 17 { args.append(contentsOf: ["--ps5-mac", ps5MAC]) }
        if portalMAC.count == 17 { args.append(contentsOf: ["--portal-mac", portalMAC]) }
        if watchMode { args.append("--watch") }
        if debugModeEnabled { args.append("--debug") }
        return args
    }

    private func launchEngineProcess(executablePath: String, arguments: [String], sessionID: UInt64, watchMode: Bool, isSudo: Bool) -> Bool {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: executablePath)
        proc.arguments = arguments

        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = pipe
        self.outputPipe?.fileHandleForReading.readabilityHandler = nil
        self.outputPipe = pipe
        self.relayProcess = proc

        pipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            if data.isEmpty {
                handle.readabilityHandler = nil
                return
            }
            Task { @MainActor [weak self] in
                guard let self, self.relaySessionID == sessionID else { return }
                self.ingestLogData(data, sessionID: sessionID)
            }
        }

        proc.terminationHandler = { [weak self] p in
            let status = p.terminationStatus
            Task { @MainActor [weak self] in
                guard let self, self.relaySessionID == sessionID else { return }
                self.outputPipe?.fileHandleForReading.readabilityHandler = nil
                self.outputPipe = nil
                self.flushRemainingLogBuffer(sessionID: sessionID)
                self.resetWorkItem?.cancel()
                self.resetWorkItem = nil
                self.streamPresenceTask?.cancel()
                self.streamPresenceTask = nil
                self.stopPreflightCountdown()
                self.stopListenCountdown()
                self.stopCooldownCountdown()
                self.relayProcess = nil

                if status == 2 && watchMode {
                    self.transition(to: .suspendedOutOfLAN)
                    return
                }
                if case .enhancingActive = self.engineState, !watchMode {
                    return
                }
                if case .error = self.engineState { return }
                if case .suspendedOutOfLAN = self.engineState { return }
                if case .disabled = self.engineState { return }
                self.transition(to: (self.ps5IP.isEmpty || self.portalIP.isEmpty) ? .needsConfiguration : .idle)
                if !isSudo || status != 0 {
                    self.appendLog("[Portal-High-Bitrate] 插件进程已安全退出 (退出码: \(status))")
                }
            }
        }

        do {
            try proc.run()
            let pid = proc.processIdentifier
            if isSudo {
                self.appendLog("[Portal-High-Bitrate] 原生 BPF 引擎已启动 (PID: \(pid))。")
            }
            self.evaluateSleepPrevention(logTransition: true)
            return true
        } catch {
            pipe.fileHandleForReading.readabilityHandler = nil
            self.outputPipe = nil
            self.relayProcess = nil
            return false
        }
    }

    private func launchPasswordlessRelay(sessionID: UInt64, watchMode: Bool) -> Bool {
        let args = ["-n", Self.privilegedEnginePath] + buildEngineArguments(watchMode: watchMode)
        return launchEngineProcess(
            executablePath: "/usr/bin/sudo",
            arguments: args,
            sessionID: sessionID,
            watchMode: watchMode,
            isSudo: true
        )
    }

    private func startPrivilegedRelay(engine: String, sessionID: UInt64, watchMode: Bool) {
        logLineBuffer.removeAll()

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let isReady = Self.isPrivilegedEngineReady(stagedPath: engine) && Self.checkPasswordlessSudo()

            DispatchQueue.main.async {
                guard let self = self, self.relaySessionID == sessionID else { return }

                if isReady {
                    self.appendLog("[Portal-High-Bitrate] PS Portal 串流增强权限已就绪，正在启动原生 BPF 引擎...")
                    if self.launchPasswordlessRelay(sessionID: sessionID, watchMode: watchMode) {
                        return
                    }
                    self.appendLog("[提示] 免密启动失败，正在重新配置串流增强权限...")
                }

                self.transition(to: .authorizing)
                self.appendLog("[Portal-High-Bitrate] 正在申请 macOS 系统管理员特权以安装原生 BPF 引擎并建立免密通道...")

                let privDir = Self.shellSingleQuoted(Self.privilegedEngineDirectory)
                let privEngine = Self.shellSingleQuoted(Self.privilegedEnginePath)
                let stagedEngine = Self.shellSingleQuoted(engine)
                let uidStr = String(getuid())
                let installCmd = [
                    "mkdir -p \(privDir)",
                    "chown root:wheel \(privDir)",
                    "chmod 755 \(privDir)",
                    "cp -f \(stagedEngine) \(privEngine)",
                    "chown root:wheel \(privEngine)",
                    "chmod 755 \(privEngine)",
                    "\(privEngine) --install-sudoers \(uidStr)"
                ].joined(separator: " && ")

                let appleScript = "do shell script \"\(Self.appleScriptEscaped(installCmd))\" with administrator privileges"

                DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                    var errorDict: NSDictionary?
                    let scriptObj = NSAppleScript(source: appleScript)
                    scriptObj?.executeAndReturnError(&errorDict)
                    let sudoReady = (errorDict == nil) && Self.checkPasswordlessSudo()

                    DispatchQueue.main.async {
                        guard let self = self, self.relaySessionID == sessionID else { return }
                        if let err = errorDict {
                            let errMsg = err[NSAppleScript.errorMessage] as? String ?? "用户取消授权"
                            self.appendLog("[提示] 串流增强权限验证未完成: \(errMsg)")
                            self.lastError = "需要管理员特权才能启用原生 BPF 引擎（\(errMsg)）。"
                            self.appendLog("[错误] \(self.lastError!)")
                            self.resetWorkItem?.cancel()
                            self.resetWorkItem = nil
                            self.stopPreflightCountdown()
                            self.stopListenCountdown()
                            self.transition(to: .error(self.lastError!))
                        } else if sudoReady {
                            self.transition(to: .starting)
                            if self.launchPasswordlessRelay(sessionID: sessionID, watchMode: watchMode) {
                                self.appendLog("[Portal-High-Bitrate] 已开启 PS Portal 串流增强权限并建立免密通道。")
                            } else {
                                self.lastError = "串流增强引擎启动失败，请检查日志。"
                                self.transition(to: .error(self.lastError!))
                            }
                        } else {
                            self.lastError = "免密通道未生效，请检查系统账户权限配置后重试。"
                            self.appendLog("[错误] \(self.lastError!)")
                            self.resetWorkItem?.cancel()
                            self.resetWorkItem = nil
                            self.stopPreflightCountdown()
                            self.stopListenCountdown()
                            self.transition(to: .error(self.lastError!))
                        }
                    }
                }
            }
        }
    }

    private func startStandardRelay(engine: String, sessionID: UInt64, watchMode: Bool) {
        let args = buildEngineArguments(watchMode: watchMode)
        if !launchEngineProcess(executablePath: engine, arguments: args, sessionID: sessionID, watchMode: watchMode, isSudo: false) {
            stopPreflightCountdown()
            stopListenCountdown()
            stopCooldownCountdown()
            lastError = "无法启动原生引擎进程"
            appendLog("[错误] \(lastError!)")
            transition(to: .error(lastError!))
        }
    }

    private func ingestLogData(_ data: Data, sessionID: UInt64) {
        logLineBuffer.append(data)
        guard let lastNewline = logLineBuffer.lastIndex(of: 0x0A) else { return }

        let completeSlice = logLineBuffer[logLineBuffer.startIndex...lastNewline]
        let remainder = Data(logLineBuffer[logLineBuffer.index(after: lastNewline)...])
        logLineBuffer = remainder

        let text = String(decoding: completeSlice, as: UTF8.self)
        let lines = text.components(separatedBy: .newlines).filter { !$0.isEmpty }
        for line in lines {
            processIncomingEngineLine(line, sessionID: sessionID)
        }
    }

    private func flushRemainingLogBuffer(sessionID: UInt64) {
        guard !logLineBuffer.isEmpty else { return }
        let text = String(decoding: logLineBuffer, as: UTF8.self)
        logLineBuffer.removeAll()
        let lines = text.components(separatedBy: .newlines).filter { !$0.isEmpty }
        for line in lines {
            processIncomingEngineLine(line, sessionID: sessionID)
        }
    }

    private func processIncomingEngineLine(_ line: String, sessionID: UInt64) {
        if line.hasPrefix("[EVENT] ") {
            let jsonPart = String(line.dropFirst("[EVENT] ".count))
            handleEngineEventJSON(jsonPart, sessionID: sessionID)
            return
        }
        appendLog(line)
        evaluateProcessOutput(line, sessionID: sessionID)
    }

    public func stopRelay() {
        releaseSleepAssertion()
        setClamshellKeepAwakeDesired(false)
        let fallbackState: PortalEngineState = (ps5IP.isEmpty || portalIP.isEmpty) ? .needsConfiguration : .idle
        terminateCurrentEngineProcess(transitionTo: fallbackState)
    }

    private func terminateCurrentEngineProcess(transitionTo targetState: PortalEngineState) {
        guard isRunning || isStopping || relayProcess != nil else {
            transition(to: targetState)
            return
        }
        appendLog("[Portal-High-Bitrate] 正在停止插件监听与引擎...")

        relaySessionID &+= 1
        let stopSessionID = relaySessionID
        transition(to: .stopping)
        stopPreflightCountdown()
        stopListenCountdown()
        stopCooldownCountdown()
        settleActiveTimerLog()

        resetWorkItem?.cancel()
        resetWorkItem = nil
        streamPresenceTask?.cancel()
        streamPresenceTask = nil

        outputPipe?.fileHandleForReading.readabilityHandler = nil
        outputPipe = nil

        let engine = FileManager.default.isExecutableFile(atPath: Self.privilegedEnginePath)
            ? Self.privilegedEnginePath
            : engineFileURL.path
        let activeProc = relayProcess
        relayProcess = nil

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            var stoppedViaSudo = false
            if FileManager.default.isExecutableFile(atPath: engine) {
                let stopProc = Process()
                stopProc.executableURL = URL(fileURLWithPath: "/usr/bin/sudo")
                stopProc.arguments = ["-n", engine, "--stop"]
                stopProc.standardOutput = FileHandle.nullDevice
                stopProc.standardError = FileHandle.nullDevice
                if (try? stopProc.run()) != nil {
                    stopProc.waitUntilExit()
                    stoppedViaSudo = (stopProc.terminationStatus == 0)
                }
            }

            if !stoppedViaSudo, let activeProc, activeProc.isRunning {
                activeProc.interrupt()
                Thread.sleep(forTimeInterval: 0.4)
                if activeProc.isRunning {
                    activeProc.terminate()
                }
            }

            DispatchQueue.main.async {
                guard let self, self.relaySessionID == stopSessionID else { return }
                self.flushRemainingLogBuffer(sessionID: stopSessionID)
                self.transition(to: targetState)
                if !stoppedViaSudo && FileManager.default.fileExists(atPath: self.pidFilePath) {
                    self.appendLog("[提示] 免密停止通道未就绪，若直连未恢复可点击右上角「恢复直连」。")
                } else {
                    self.appendLog("[Portal-High-Bitrate] 插件已停止，网络路由恢复直连。")
                }
            }
        }
    }

    public func stopRelaySynchronouslyForTermination() {
        wakeRecoveryTask?.cancel()
        wakeRecoveryTask = nil
        pendingRestartTask?.cancel()
        pendingRestartTask = nil
        gatewayVerifyTask?.cancel()
        gatewayVerifyTask = nil
        macMismatchTask?.cancel()
        macMismatchTask = nil
        stopInternalPowerObserver()
        stopSleepPolicyTimer()
        releaseSleepAssertion()

        let hasPidFile = FileManager.default.fileExists(atPath: pidFilePath)
        let needsClamshellCleanup = clamshellDesiredState || isClamshellKeepAwakeActive ||
            FileManager.default.fileExists(atPath: Self.clamshellStateFilePath)
        guard isRunning || isListening || hasPidFile || needsClamshellCleanup else { return }

        stopPreflightCountdown()
        stopListenCountdown()
        stopCooldownCountdown()
        resetWorkItem?.cancel()
        resetWorkItem = nil
        streamPresenceTask?.cancel()
        streamPresenceTask = nil
        outputPipe?.fileHandleForReading.readabilityHandler = nil
        outputPipe = nil

        let engine = FileManager.default.isExecutableFile(atPath: Self.privilegedEnginePath)
            ? Self.privilegedEnginePath
            : engineFileURL.path
        var stoppedViaSudo = false
        if FileManager.default.isExecutableFile(atPath: engine) && (isRunning || isListening || hasPidFile) {
            let stopProc = Process()
            stopProc.executableURL = URL(fileURLWithPath: "/usr/bin/sudo")
            stopProc.arguments = ["-n", engine, "--stop"]
            stopProc.standardOutput = FileHandle.nullDevice
            stopProc.standardError = FileHandle.nullDevice
            if (try? stopProc.run()) != nil {
                stopProc.waitUntilExit()
                stoppedViaSudo = (stopProc.terminationStatus == 0)
            }
        }
        if needsClamshellCleanup && FileManager.default.isExecutableFile(atPath: engine) {
            let restoreProc = Process()
            restoreProc.executableURL = URL(fileURLWithPath: "/usr/bin/sudo")
            restoreProc.arguments = ["-n", engine, "--clamshell-keepawake", "off"]
            restoreProc.standardOutput = FileHandle.nullDevice
            restoreProc.standardError = FileHandle.nullDevice
            if (try? restoreProc.run()) != nil {
                restoreProc.waitUntilExit()
            }
            clamshellDesiredState = false
            clamshellLastAppliedState = false
            isClamshellKeepAwakeActive = false
        }

        if !stoppedViaSudo, let activeProc = relayProcess, activeProc.isRunning {
            activeProc.interrupt()
            Thread.sleep(forTimeInterval: 0.3)
            if activeProc.isRunning {
                activeProc.terminate()
            }
        }
        relayProcess = nil
        transition(to: .disabled)
    }

    public func restoreNetworkDirect() {
        bootstrapSupportDirectory()
        let engine = FileManager.default.isExecutableFile(atPath: Self.privilegedEnginePath)
            ? Self.privilegedEnginePath
            : engineFileURL.path
        guard FileManager.default.isExecutableFile(atPath: engine) else {
            appendLog("[错误] 未找到原生引擎，无法执行网络复原。")
            return
        }
        appendLog("[Portal-High-Bitrate] 正在执行紧急网络直连复原 (--restore)...")
        let iface = selectedInterface
        let ps5 = ps5IP.trimmingCharacters(in: .whitespacesAndNewlines)
        let portal = portalIP.trimmingCharacters(in: .whitespacesAndNewlines)

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            var args = ["-n", engine, "--restore", "--interface", iface]
            if !ps5.isEmpty { args.append(contentsOf: ["--ps5", ps5]) }
            if !portal.isEmpty { args.append(contentsOf: ["--portal", portal]) }

            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/usr/bin/sudo")
            proc.arguments = args
            let pipe = Pipe()
            proc.standardOutput = pipe
            proc.standardError = pipe
            var ok = false
            var outputData = Data()
            if (try? proc.run()) != nil {
                outputData = pipe.fileHandleForReading.readDataToEndOfFile()
                proc.waitUntilExit()
                ok = (proc.terminationStatus == 0)
            }

            if ok {
                let text = String(data: outputData, encoding: .utf8) ?? ""
                DispatchQueue.main.async {
                    for line in text.components(separatedBy: .newlines) where !line.isEmpty {
                        self?.appendLog(line)
                    }
                    self?.stopPreflightCountdown()
                    self?.stopListenCountdown()
                    self?.stopCooldownCountdown()
                    if let self {
                        self.transition(to: (self.ps5IP.isEmpty || self.portalIP.isEmpty) ? .needsConfiguration : .idle)
                    }
                }
            } else {
                var shellCmd = "\(Self.shellSingleQuoted(engine)) --restore --interface \(Self.shellSingleQuoted(iface))"
                if !ps5.isEmpty { shellCmd += " --ps5 \(Self.shellSingleQuoted(ps5))" }
                if !portal.isEmpty { shellCmd += " --portal \(Self.shellSingleQuoted(portal))" }
                var errDict: NSDictionary?
                NSAppleScript(source: "do shell script \"\(Self.appleScriptEscaped(shellCmd))\" with administrator privileges")?.executeAndReturnError(&errDict)
                DispatchQueue.main.async {
                    if errDict == nil {
                        self?.appendLog("[Portal-High-Bitrate] 网络直连路由已复原。")
                        self?.stopPreflightCountdown()
                        self?.stopListenCountdown()
                        self?.stopCooldownCountdown()
                        if let self {
                            self.transition(to: (self.ps5IP.isEmpty || self.portalIP.isEmpty) ? .needsConfiguration : .idle)
                        }
                    } else {
                        self?.appendLog("[提示] 网络复原未完成或已取消授权。")
                    }
                }
            }
        }
    }

    // MARK: - 网络变化监听 / 状态事件 / 通知 / 串流生命周期监测

    private func startNetworkPathMonitor() {
        pathMonitor?.cancel()
        let monitor = NWPathMonitor()
        monitor.pathUpdateHandler = { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.pathDebounceTask?.cancel()
                self.pathDebounceTask = Task { @MainActor [weak self] in
                    try? await Task.sleep(for: .seconds(1.5))
                    guard let self, !Task.isCancelled else { return }
                    self.handleNetworkPathStabilized()
                }
            }
        }
        monitor.start(queue: pathMonitorQueue)
        pathMonitor = monitor
    }

    private func isPS5OnDirectLAN() -> Bool {
        let trimmedPS5 = ps5IP.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedPortal = portalIP.trimmingCharacters(in: .whitespacesAndNewlines)
        guard Self.isValidUnicastIPv4(trimmedPS5),
              Self.isValidUnicastIPv4(trimmedPortal) else { return false }
        guard let subnet = ActiveInterfaceInfo.ipv4SubnetInfo(for: selectedInterface) else {
            return false
        }
        let ps5Val = PortalLanDiscovery.ipToComparable(trimmedPS5)
        let portalVal = PortalLanDiscovery.ipToComparable(trimmedPortal)
        return ps5Val != 0 && portalVal != 0 &&
            (ps5Val & subnet.mask) == (subnet.ip & subnet.mask) &&
            (portalVal & subnet.mask) == (subnet.ip & subnet.mask)
    }

    private func handleNetworkPathStabilized() {
        guard !isSystemAsleep else { return }
        detectInterfaces()
        guard autoWatchEnabled else { return }

        if isPS5OnDirectLAN() {
            let needsRecovery: Bool
            switch engineState {
            case .suspendedOutOfLAN, .idle:
                needsRecovery = true
            default:
                needsRecovery = (wakeRecoveryTask != nil)
            }
            if needsRecovery {
                wakeRecoveryTask?.cancel()
                wakeRecoveryTask = nil
                if case .suspendedOutOfLAN = engineState {
                    appendLog("[自动] 已连回目标局域网，正在恢复自动监听。")
                    ensureAutoWatchRunning(reason: "重新连入目标局域网")
                } else {
                    ensureAutoWatchRunning(reason: "网络链路就绪恢复监听")
                }
            }
        } else {
            wakeRecoveryTask?.cancel()
            wakeRecoveryTask = nil
            suspendAutoWatchForOutOfLAN(reason: "当前网络已切换或与目标设备不在同一子网")
        }
    }

    // MARK: - 自动守望期间防休眠与独立内置电池策略

    nonisolated private static func readInternalBatterySnapshot() -> (hasInternalBattery: Bool, isOnAC: Bool, batteryPercent: Int, isLowPowerMode: Bool) {
        let isLowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        if let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
           let list = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef] {
            let providing = (IOPSGetProvidingPowerSourceType(blob)?.takeRetainedValue() as? String) ?? ""
            for ps in list {
                guard let desc = IOPSGetPowerSourceDescription(blob, ps)?.takeUnretainedValue() as? [String: Any] else {
                    continue
                }
                let type = desc[kIOPSTypeKey] as? String ?? ""
                guard type == kIOPSInternalBatteryType else { continue }
                let stateStr = desc[kIOPSPowerSourceStateKey] as? String ?? ""
                let isOnAC = (stateStr == kIOPSACPowerValue) || (providing == kIOPSACPowerValue)
                let cur = desc[kIOPSCurrentCapacityKey] as? Int ?? 100
                let maxCap = max(1, desc[kIOPSMaxCapacityKey] as? Int ?? 100)
                let pct = min(100, max(0, Int((Double(cur) / Double(maxCap)) * 100.0)))
                return (true, isOnAC, pct, isLowPower)
            }
        }
        return (false, true, 100, isLowPower)
    }

    private func startInternalPowerObserver() {
        let initialSnap = Self.readInternalBatterySnapshot()
        isMacLaptop = initialSnap.hasInternalBattery

        if internalPowerRunLoopSource == nil {
            let context = UnsafeMutableRawPointer(Unmanaged.passUnretained(self).toOpaque())
            let source = IOPSNotificationCreateRunLoopSource({ info in
                guard let info else { return }
                let mgr = Unmanaged<PortalRelayManager>.fromOpaque(info).takeUnretainedValue()
                Task { @MainActor in
                    mgr.evaluateSleepPrevention(logTransition: true)
                }
            }, context).takeRetainedValue()
            CFRunLoopAddSource(CFRunLoopGetMain(), source, CFRunLoopMode.defaultMode)
            internalPowerRunLoopSource = source
        }

        if lowPowerModeObserver == nil {
            lowPowerModeObserver = NotificationCenter.default.addObserver(
                forName: Notification.Name.NSProcessInfoPowerStateDidChange,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.evaluateSleepPrevention(logTransition: true)
                }
            }
        }
    }

    private func stopInternalPowerObserver() {
        if let source = internalPowerRunLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, CFRunLoopMode.defaultMode)
            internalPowerRunLoopSource = nil
        }
        if let obs = lowPowerModeObserver {
            NotificationCenter.default.removeObserver(obs)
            lowPowerModeObserver = nil
        }
    }

    private func performClamshellSelfHealIfNeeded() {
        guard FileManager.default.fileExists(atPath: Self.clamshellStateFilePath) else { return }
        if !autoWatchEnabled || !preventSleepInAutoWatch || !allowClamshellKeepAwake || !isMacLaptop {
            setClamshellKeepAwakeDesired(false, forceCheck: true)
        }
    }

    private func startSleepPolicyTimerIfNeeded() {
        guard autoWatchEnabled,
              preventSleepInAutoWatch,
              (sleepPreventMode == .scheduled || sleepPreventMode == .idleTimeout) else {
            stopSleepPolicyTimer()
            return
        }
        guard sleepPolicyTimer == nil else { return }
        let timer = Timer(timeInterval: 60.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.evaluateSleepPrevention(logTransition: true)
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        sleepPolicyTimer = timer
    }

    private func stopSleepPolicyTimer() {
        sleepPolicyTimer?.invalidate()
        sleepPolicyTimer = nil
    }

    private func isWithinScheduledWatchWindow() -> Bool {
        if scheduleStartHour == scheduleEndHour { return true }
        let hour = Calendar.current.component(.hour, from: Date())
        if scheduleStartHour < scheduleEndHour {
            return hour >= scheduleStartHour && hour < scheduleEndHour
        }
        return hour >= scheduleStartHour || hour < scheduleEndHour
    }

    public func evaluateSleepPrevention(logTransition: Bool) {
        let snap = Self.readInternalBatterySnapshot()
        if isMacLaptop != snap.hasInternalBattery {
            isMacLaptop = snap.hasInternalBattery
        }

        let engineEligible: Bool
        switch engineState {
        case .starting, .autoWatching, .autoBursting, .enhancingActive:
            engineEligible = true
        default:
            engineEligible = false
        }

        guard autoWatchEnabled,
              preventSleepInAutoWatch,
              !suspendedBySleep,
              engineEligible else {
            releaseSleepAssertion()
            setClamshellKeepAwakeDesired(false)
            if !autoWatchEnabled {
                sleepPreventionStatusText = ""
                lastSleepPolicyLogKey = ""
            } else if !preventSleepInAutoWatch {
                sleepPreventionStatusText = "防休眠已关闭 · 允许正常休眠"
                if logTransition && lastSleepPolicyLogKey != "disabled_by_user" {
                    lastSleepPolicyLogKey = "disabled_by_user"
                    appendLog("[自动] 已关闭防休眠，Mac 闲置时可正常进入休眠。")
                }
            } else if case .suspendedOutOfLAN = engineState {
                sleepPreventionStatusText = "不在家庭网络 · 允许休眠"
                lastSleepPolicyLogKey = "out_of_lan"
            } else {
                sleepPreventionStatusText = "待命未启动 · 允许休眠"
            }
            return
        }

        var blockStatusText: String? = nil
        var blockLogKey: String? = nil
        var blockLogLine: String? = nil

        switch sleepPreventMode {
        case .always:
            break
        case .scheduled:
            if !isWithinScheduledWatchWindow() {
                let startStr = String(format: "%02d:00", scheduleStartHour)
                let endStr = String(format: "%02d:00", scheduleEndHour)
                blockStatusText = "非设定时段 · 允许休眠"
                blockLogKey = "outside_schedule_\(scheduleStartHour)_\(scheduleEndHour)"
                blockLogLine = "[自动] 当前不在防休眠时段（\(startStr)–\(endStr)），允许 Mac 正常休眠。"
            }
        case .idleTimeout:
            let userIdle = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .null)
            let portalIdle = Date().timeIntervalSince(lastPortalActivityAt)
            let effectiveIdle = min(userIdle, portalIdle)
            if effectiveIdle >= Double(idleTimeoutHours * 3600) {
                blockStatusText = "闲置超 \(idleTimeoutHours) 小时 · 允许休眠"
                blockLogKey = "idle_timeout_\(idleTimeoutHours)"
                blockLogLine = "[自动] 连续 \(idleTimeoutHours) 小时无键鼠及 Portal 活动，允许 Mac 正常休眠。"
            }
        }

        if blockStatusText == nil && snap.hasInternalBattery {
            if powerCondition == .acOnly && !snap.isOnAC {
                blockStatusText = "未接电源 · 允许休眠"
                blockLogKey = "battery_ac_only"
                blockLogLine = "[自动] 当前使用电池供电（已设为仅插电生效），允许 Mac 正常休眠。"
            } else if !snap.isOnAC && snap.batteryPercent <= lowBatteryThreshold {
                blockStatusText = "低电量 ≤\(lowBatteryThreshold)% · 允许休眠"
                blockLogKey = "low_battery_\(lowBatteryThreshold)"
                blockLogLine = "[自动] 电池电量（\(snap.batteryPercent)%）低于 \(lowBatteryThreshold)% 阈值，允许 Mac 正常休眠。"
            } else if !snap.isOnAC && snap.isLowPowerMode {
                blockStatusText = "系统低电量模式 · 允许休眠"
                blockLogKey = "low_power_mode"
                blockLogLine = "[自动] 系统低电量模式已开启，允许 Mac 正常休眠。"
            }
        }

        if let statusText = blockStatusText {
            releaseSleepAssertion()
            setClamshellKeepAwakeDesired(false)
            sleepPreventionStatusText = statusText
            if logTransition, let key = blockLogKey, let line = blockLogLine, lastSleepPolicyLogKey != key {
                lastSleepPolicyLogKey = key
                appendLog(line)
            }
            return
        }

        let wasHolding = isSleepAssertionActive
        acquireSleepAssertionIfNeeded()

        let shouldHoldClamshell = snap.hasInternalBattery &&
            allowClamshellKeepAwake &&
            isSleepAssertionActive &&
            snap.isOnAC &&
            (relayProcess?.isRunning == true)
        setClamshellKeepAwakeDesired(shouldHoldClamshell)
        refreshSleepPreventionStatusLabel()

        let activeKey = "active_\(shouldHoldClamshell ? "clamshell" : "idle")_\(sleepPreventMode.rawValue)_\(powerCondition.rawValue)"
        if logTransition && (!wasHolding || lastSleepPolicyLogKey != activeKey) {
            lastSleepPolicyLogKey = activeKey
            if shouldHoldClamshell {
                appendLog("[自动] 已开启插电合盖防休眠（拔电、脱离目标局域网或退出后自动恢复）。")
            } else if isSleepAssertionActive {
                let acSuffix = (snap.hasInternalBattery && powerCondition == .acOnly) ? "，仅接通电源时生效" : ""
                appendLog("[自动] 已阻止系统闲置休眠（显示器可正常熄灭\(acSuffix)）。")
            }
        }
    }

    private func refreshSleepPreventionStatusLabel() {
        guard isSleepAssertionActive else { return }
        if isClamshellKeepAwakeActive || clamshellDesiredState {
            sleepPreventionStatusText = "合盖防休眠生效中"
        } else {
            sleepPreventionStatusText = "防休眠生效中 · 屏幕可息屏"
        }
    }

    private func acquireSleepAssertionIfNeeded() {
        guard sleepAssertionID == 0 else {
            isSleepAssertionActive = true
            return
        }
        var newID: IOPMAssertionID = 0
        let res = IOPMAssertionCreateWithName(
            kIOPMAssertionTypePreventUserIdleSystemSleep as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            "Portal-High-Bitrate PS Portal 自动增强" as CFString,
            &newID
        )
        if res == kIOReturnSuccess {
            sleepAssertionID = newID
            isSleepAssertionActive = true
        }
    }

    private func releaseSleepAssertion() {
        if sleepAssertionID != 0 {
            IOPMAssertionRelease(sleepAssertionID)
            sleepAssertionID = 0
        }
        isSleepAssertionActive = false
    }

    private func setClamshellKeepAwakeDesired(_ desired: Bool, forceCheck: Bool = false) {
        clamshellDesiredState = desired
        if !forceCheck && clamshellLastAppliedState == desired {
            return
        }
        guard !clamshellApplyInFlight else { return }
        runNextClamshellApplyStep(forceOffIfNeeded: forceCheck && !desired)
    }

    private func runNextClamshellApplyStep(forceOffIfNeeded: Bool = false) {
        let target = clamshellDesiredState
        if !forceOffIfNeeded && clamshellLastAppliedState == target {
            return
        }
        let engine = FileManager.default.isExecutableFile(atPath: Self.privilegedEnginePath)
            ? Self.privilegedEnginePath
            : engineFileURL.path
        guard FileManager.default.isExecutableFile(atPath: engine) else {
            isClamshellKeepAwakeActive = false
            return
        }
        clamshellApplyInFlight = true
        Task.detached(priority: .userInitiated) { [weak self] in
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/usr/bin/sudo")
            proc.arguments = ["-n", engine, "--clamshell-keepawake", target ? "on" : "off"]
            proc.standardOutput = FileHandle.nullDevice
            proc.standardError = FileHandle.nullDevice
            var ok = false
            if (try? proc.run()) != nil {
                proc.waitUntilExit()
                ok = (proc.terminationStatus == 0)
            }
            await MainActor.run { [weak self] in
                guard let self else { return }
                self.clamshellApplyInFlight = false
                if ok {
                    self.clamshellLastAppliedState = target
                    self.isClamshellKeepAwakeActive = target
                    self.refreshSleepPreventionStatusLabel()
                } else if !target {
                    self.isClamshellKeepAwakeActive = false
                    self.refreshSleepPreventionStatusLabel()
                }
                if self.clamshellDesiredState != target {
                    self.runNextClamshellApplyStep()
                }
            }
        }
    }

    private func handleEngineEventJSON(_ rawJSON: String, sessionID: UInt64) {
        guard sessionID == relaySessionID,
              let data = rawJSON.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let type = obj["type"] as? String else { return }

        switch type {
        case "preflight":
            let seconds = (obj["seconds"] as? Int) ?? 20
            stopCooldownCountdown()
            startPreflightCountdown(seconds: seconds)
            appendTimedLog(kind: "preflight", total: seconds, text: "[连接] 正在确认 PS5 在线状态（剩余 \(seconds)s）")

        case "state":
            guard let stateName = obj["state"] as? String else { return }
            switch stateName {
            case "watching":
                let result = obj["result"] as? String
                stopPreflightCountdown()
                stopListenCountdown()
                if result == "timeout" {
                    let cooldown = (obj["cooldown"] as? Int) ?? 20
                    let hint = (obj["hint"] as? String) ?? "none"
                    startCooldownCountdown(seconds: cooldown)
                    transition(to: .autoWatching)
                    if hint == "firmware" {
                        settleActiveTimerLog()
                        appendLog("[提示] 检测到固件协议变更，已按原版直连放行")
                    } else {
                        appendTimedLog(kind: "timeout", total: cooldown, text: "[提示] 连接超时未完成协商（\(cooldown)s 后恢复待命，剩余 \(cooldown)s）")
                        if hint == "no_data" {
                            appendLog("[提示] 未收到 Portal 数据，请检查路由器 AP 隔离")
                        } else if hint == "ipv6" {
                            appendLog("[提示] 检测到 IPv6 串流，请在路由器或 PS5 中关闭 IPv6")
                        }
                    }
                } else if result == "already_streaming" {
                    let cooldown = (obj["cooldown"] as? Int) ?? 10
                    startCooldownCountdown(seconds: cooldown)
                    if !isStreamActive {
                        transition(to: .alreadyStreamingHint)
                    }
                    appendTimedLog(kind: "already_streaming", total: cooldown, text: "[提示] 检测到已有串流，断开重连后生效（剩余 \(cooldown)s）")
                } else if result == "preflight_timeout" {
                    settleActiveTimerLog()
                    stopCooldownCountdown()
                    transition(to: .autoWatching)
                    appendLog("[提示] PS5 未响应在线检测，返回待命")
                } else if result == "stream_ended" {
                    settleActiveTimerLog()
                    stopCooldownCountdown()
                    transition(to: .autoWatching)
                } else if result == "enhanced", case .enhancingActive = engineState {
                    return
                } else {
                    settleActiveTimerLog()
                    stopCooldownCountdown()
                    if case .autoBursting = engineState {
                        transition(to: .autoWatching)
                    } else if case .starting = engineState {
                        transition(to: .autoWatching)
                    } else if case .authorizing = engineState {
                        transition(to: .autoWatching)
                    } else if case .alreadyStreamingHint = engineState {
                        transition(to: .autoWatching)
                    }
                    appendLog("[待命] 等待 PS Portal 连接 PS5")
                }
            case "bursting":
                let seconds = (obj["seconds"] as? Int) ?? 120
                lastPortalActivityAt = Date()
                stopPreflightCountdown()
                stopCooldownCountdown()
                transition(to: .autoBursting)
                startListenCountdown(seconds: seconds)
                appendTimedLog(kind: "handshake", total: seconds, text: "[握手] 正在协商码率，请在 Portal 点击连接（剩余 \(seconds)s）")
            case "streaming":
                let bitrateInt = (obj["bitrate"] as? Int) ?? Int((obj["bitrate"] as? String) ?? "") ?? 100
                let tag = "\(bitrateInt)M"
                lastPortalActivityAt = Date()
                stopPreflightCountdown()
                stopListenCountdown()
                stopCooldownCountdown()
                settleActiveTimerLog(outcome: "enhanced")
                if case .enhancingActive = engineState {
                    return
                }
                saveConfig()
                transition(to: .enhancingActive(bitrateTag: tag))
                appendLog("[生效] \(bitrateInt) Mbps 已生效 · 画面直连传输中")
                sendEnhancementNotification(bitrateTag: tag)
            case "listening":
                let seconds = (obj["seconds"] as? Int) ?? 120
                stopPreflightCountdown()
                stopCooldownCountdown()
                transition(to: .manualListening(remainingSeconds: seconds))
                startListenCountdown(seconds: seconds)
                appendTimedLog(kind: "handshake", total: seconds, text: "[握手] 正在协商码率，请在 Portal 点击连接（剩余 \(seconds)s）")
            case "out_of_lan":
                stopPreflightCountdown()
                stopListenCountdown()
                stopCooldownCountdown()
                settleActiveTimerLog()
                transition(to: .suspendedOutOfLAN)
            default:
                break
            }

        case "cooldown_ended":
            stopCooldownCountdown()
            settleActiveTimerLog()
            if case .alreadyStreamingHint = engineState {
                transition(to: .autoWatching)
            }
            appendLog("[待命] 冷却结束，等待 PS Portal 连接 PS5")

        case "stream_ended":
            handleStreamEndedEvent(sessionID: sessionID)

        case "stream_enhanced":
            let bitrateInt = (obj["bitrate"] as? Int) ?? Int((obj["bitrate"] as? String) ?? "") ?? 100
            let tag = "\(bitrateInt)M"
            lastPortalActivityAt = Date()
            stopPreflightCountdown()
            stopListenCountdown()
            stopCooldownCountdown()
            settleActiveTimerLog(outcome: "enhanced")
            saveConfig()
            let wasActive: Bool = { if case .enhancingActive = engineState { return true }; return false }()
            transition(to: .enhancingActive(bitrateTag: tag))
            if !wasActive {
                appendLog("[生效] \(bitrateInt) Mbps 已生效 · 画面直连传输中")
                sendEnhancementNotification(bitrateTag: tag)
            }
            if !autoWatchEnabled {
                startStreamPresenceMonitor()
            }

        case "already_streaming":
            if !isStreamActive {
                transition(to: .alreadyStreamingHint)
            }

        case "peer_mac":
            guard let role = obj["role"] as? String,
                  let macRaw = obj["mac"] as? String,
                  let norm = LanOuiDatabase.normalizeMAC(macRaw), norm.count == 17 else { return }
            var changed = false
            if role == "ps5" && ps5MAC != norm {
                ps5MAC = norm
                changed = true
            } else if role == "portal" && portalMAC != norm {
                portalMAC = norm
                changed = true
            }
            if homeGatewayMAC.isEmpty {
                let (gwIP, _) = ActiveInterfaceInfo.detectGatewayAndInterface()
                if let gwMAC = Self.resolveGatewayMAC(gatewayIP: gwIP, interfaceName: selectedInterface) {
                    homeGatewayMAC = gwMAC
                    changed = true
                }
            }
            if changed { saveConfig() }

        case "ip_updated":
            guard let role = obj["role"] as? String,
                  let newIP = obj["ip"] as? String,
                  Self.isValidUnicastIPv4(newIP) else { return }
            if role == "ps5" && ps5IP != newIP {
                ps5IP = newIP
                lastConfiguredPS5IP = newIP
                saveConfig()
            } else if role == "portal" && portalIP != newIP {
                portalIP = newIP
                lastConfiguredPortalIP = newIP
                saveConfig()
            }

        case "mac_mismatch":
            let role = (obj["role"] as? String) ?? "ps5"
            let ipStr = (obj["ip"] as? String) ?? ""
            handleMacMismatchEvent(role: role, ip: ipStr)

        case "firmware_layout_changed":
            appendLog("[警告] 检测到索尼新固件握手结构变更，已放行原版直连以保证正常连接。")

        case "route_mismatch":
            if autoWatchEnabled {
                transition(to: .suspendedOutOfLAN)
            }

        case "error":
            let code = (obj["code"] as? String) ?? "unknown"
            lastError = "引擎运行异常 (\(code))"
            transition(to: .error(lastError!))

        default:
            break
        }
    }

    private func handleMacMismatchEvent(role: String, ip: String) {
        guard macMismatchTask == nil else { return }
        let iface = selectedInterface
        let boundPS5MAC = ps5MAC.lowercased()
        let savedGwMAC = homeGatewayMAC.lowercased()
        let (gwIP, _) = ActiveInterfaceInfo.detectGatewayAndInterface()

        macMismatchTask = Task.detached(priority: .userInitiated) { [weak self] in
            let currentGwMAC = Self.resolveGatewayMAC(gatewayIP: gwIP, interfaceName: iface)?.lowercased() ?? ""
            let isForeignGateway = !savedGwMAC.isEmpty && !currentGwMAC.isEmpty && currentGwMAC != savedGwMAC

            let subnetInfo = ActiveInterfaceInfo.ipv4SubnetInfo(for: iface)
            let bcasts = subnetInfo.map { ["255.255.255.255", $0.broadcast] } ?? ["255.255.255.255"]
            let ddp = PortalLanDiscovery.probePlayStationDDP(
                targetIPs: [],
                broadcastIPs: bcasts,
                interfaceName: iface,
                timeoutMs: 550
            )
            let arpNow = Self.collectPortalScanArpSnapshot(targetIface: iface, activeIfaceNames: [iface], localIP: "", gatewayIP: gwIP)

            var relocatedPS5IP: String? = nil
            if role == "ps5" {
                if !boundPS5MAC.isEmpty,
                   let match = arpNow.values.first(where: { $0.mac.lowercased() == boundPS5MAC }) {
                    relocatedPS5IP = match.ip
                } else if !isForeignGateway, let firstDDP = ddp.keys.first {
                    relocatedPS5IP = firstDDP
                }
            }

            await MainActor.run { [weak self] in
                guard let self else { return }
                self.macMismatchTask = nil
                if let newPS5IP = relocatedPS5IP, newPS5IP != self.ps5IP {
                    self.ps5IP = newPS5IP
                    self.lastConfiguredPS5IP = newPS5IP
                    self.saveConfig()
                    self.appendLog("[自动] 已自动定位移动后的 PS5 新 IP: \(newPS5IP)（原 \(ip)），正在重连监听。")
                    self.restartAutoWatchIfIdle(reason: "PS5 IP 已自动更新")
                } else if isForeignGateway && ddp.isEmpty {
                    self.suspendAutoWatchForOutOfLAN(reason: "当前网络网关与家庭网络不一致，且未发现 PS5")
                }
            }
        }
    }

    private func handleStreamEndedEvent(sessionID: UInt64) {
        guard sessionID == relaySessionID else { return }
        streamPresenceTask?.cancel()
        streamPresenceTask = nil
        consecutivePortalMisses = 0
        stopPreflightCountdown()
        stopListenCountdown()
        stopCooldownCountdown()
        settleActiveTimerLog()

        let ps5 = ps5IP.trimmingCharacters(in: .whitespacesAndNewlines)
        let iface = selectedInterface
        let watchOn = autoWatchEnabled

        Task.detached(priority: .userInitiated) { [weak self] in
            var isStandby = false
            if !ps5.isEmpty {
                let ddp = PortalLanDiscovery.probePlayStationDDP(
                    targetIPs: [ps5],
                    broadcastIPs: [],
                    interfaceName: iface,
                    timeoutMs: 250
                )
                isStandby = (ddp[ps5]?.isStandby == true)
            }
            await MainActor.run { [weak self] in
                guard let self, sessionID == self.relaySessionID else { return }
                let msg = isStandby ? "PS5 已待机，返回待命" : "串流已结束，返回待命"
                if watchOn && self.relayProcess?.isRunning == true {
                    self.transition(to: .autoWatching)
                    self.appendLog("[自动] \(msg)")
                } else if watchOn {
                    self.transition(to: .idle)
                    self.ensureAutoWatchRunning(reason: msg)
                } else {
                    self.transition(to: (self.ps5IP.isEmpty || self.portalIP.isEmpty) ? .needsConfiguration : .idle)
                    self.appendLog("[自动] \(msg)")
                }
            }
        }
    }

    private func startStreamPresenceMonitor() {
        streamPresenceTask?.cancel()
        consecutivePortalMisses = 0
        let iface = selectedInterface
        let ps5 = ps5IP
        let portal = portalIP

        streamPresenceTask = Task.detached { [weak self] in
            try? await Task.sleep(for: .seconds(20))
            while !Task.isCancelled {
                let ddp = PortalLanDiscovery.probePlayStationDDP(
                    targetIPs: ps5.isEmpty ? [] : [ps5],
                    broadcastIPs: [],
                    interfaceName: iface,
                    timeoutMs: 320
                )
                let ps5Standby = (ddp[ps5]?.isStandby == true)

                if !portal.isEmpty {
                    PortalLanDiscovery.probeHostsViaICMP(
                        ips: [portal],
                        interfaceName: iface,
                        batchSize: 1,
                        batchDelayUs: 0
                    )
                    PortalLanDiscovery.probeHostsViaUDP(
                        ips: [portal],
                        ports: [5353],
                        interfaceName: iface,
                        batchSize: 1,
                        batchDelayUs: 0
                    )
                }
                try? await Task.sleep(for: .milliseconds(450))
                let arpNow = Self.collectPortalScanArpSnapshot(
                    targetIface: iface,
                    activeIfaceNames: [iface],
                    localIP: "",
                    gatewayIP: ""
                )
                let portalAlive = !portal.isEmpty && arpNow[portal] != nil

                let shouldEnd = await MainActor.run { [weak self] () -> Bool in
                    guard let self else { return true }
                    guard case .enhancingActive = self.engineState else { return true }
                    if ps5Standby {
                        self.endEnhancementSession(reason: "PS5 已进入待机状态，返回自动待命")
                        return true
                    }
                    if portalAlive {
                        self.consecutivePortalMisses = 0
                        return false
                    } else {
                        self.consecutivePortalMisses += 1
                        if self.consecutivePortalMisses >= 3 {
                            self.endEnhancementSession(reason: "连续三次未检测到 Portal 在线（串流已退出），返回自动待命")
                            return true
                        }
                        return false
                    }
                }
                if shouldEnd { break }
                try? await Task.sleep(for: .seconds(20))
            }
        }
    }

    private func sendEnhancementNotification(bitrateTag: String) {
        guard notificationsEnabled,
              Bundle.main.bundleIdentifier != nil,
              Bundle.main.bundleURL.pathExtension == "app" else { return }
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = "PS Portal 画质增强已启用"
            content.body = "本次串流目标码率已设为 \(bitrateTag)（视频直连不经 Mac）"
            content.sound = .default
            let req = UNNotificationRequest(identifier: "com.rabbit.portal-high-bitrate.enhanced.\(UUID().uuidString)", content: content, trigger: nil)
            center.add(req, withCompletionHandler: nil)
        }
    }

    private func evaluateProcessOutput(_ line: String, sessionID: UInt64) {
        guard sessionID == relaySessionID else { return }
        if line.contains("监听通道已就绪") || line.contains("增强通道已就绪") || line.contains("网络协商就绪") || line.contains("READY: connect Portal") || line.contains("EXPERIMENT READY") || line.contains("BASELINE READY") {
            stopCooldownCountdown()
            transition(to: .manualListening(remainingSeconds: 120))
            startListenCountdown(seconds: 120)
        } else if line.contains("PS5 reported high target bitrate") || line.contains("Target confirmed") || line.contains("[ACCEPTED]") || line.contains("已确认并接受高码率协商") || line.contains("并保持视频直连") || line.contains("已提前交还直连") {
            stopListenCountdown()
            stopCooldownCountdown()
            saveConfig()
            transition(to: .enhancingActive(bitrateTag: targetBitrate.shortTag))
            startStreamPresenceMonitor()
            if !autoWatchEnabled {
                scheduleRelayReset(after: 1.5, sessionID: sessionID)
            }
        } else if line.contains("检测到设备 MAC 冲突") || line.contains("已中止中继以保护网络") || line.hasPrefix("[错误]") {
            stopListenCountdown()
            stopCooldownCountdown()
            lastError = line
            transition(to: .error(line))
            scheduleRelayReset(after: 0.4, sessionID: sessionID)
        } else if line.contains("未生效") || line.contains("未检测到 PS Portal 握手请求") || line.contains("NOT APPLIED") || line.contains("索尼新固件握手结构变更") {
            stopListenCountdown()
            stopCooldownCountdown()
            if line.contains("索尼新固件握手结构变更") {
                lastError = "检测到索尼新固件握手结构变更，已按原版直连放行以保证正常连接。"
            } else {
                lastError = "120 秒内未检测到 PS Portal 连接握手，或设备仍处于休眠状态。"
            }
            transition(to: .idle)
            scheduleRelayReset(after: 0.8, sessionID: sessionID)
        } else if line.contains("未确认目标码率") || line.contains("UNCONFIRMED") {
            stopListenCountdown()
            stopCooldownCountdown()
            lastError = "已发送码率参数修改，但未检测到 PS5 连续 3 次高码率确认。"
            transition(to: .idle)
            scheduleRelayReset(after: 0.8, sessionID: sessionID)
        } else if line.contains("RESTORATION FAILED") || line.contains("路由恢复异常") {
            stopListenCountdown()
            stopCooldownCountdown()
            lastError = "网络恢复异常，请检查网络配置。"
            transition(to: .error(lastError!))
            scheduleRelayReset(after: 0.8, sessionID: sessionID)
        } else if !autoWatchEnabled && (line.contains("报告存档:") || line.contains("report.json") || line.contains("引擎模式:")) {
            scheduleRelayReset(after: 1.0, sessionID: sessionID)
        }
    }

    private func scheduleRelayReset(after delay: TimeInterval, sessionID: UInt64) {
        resetWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self = self, self.relaySessionID == sessionID else { return }
            self.flushRemainingLogBuffer(sessionID: sessionID)
            self.stopListenCountdown()
            self.relayProcess = nil
            self.resetWorkItem = nil
            if case .enhancingActive = self.engineState {
                return
            }
            if case .error = self.engineState { return }
            self.transition(to: (self.ps5IP.isEmpty || self.portalIP.isEmpty) ? .needsConfiguration : .idle)
        }
        resetWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    public func appendLog(_ text: String) {
        lastLogAppendAt = Date()
        let formattedLine: String
        if debugModeEnabled {
            let df = DateFormatter()
            df.dateFormat = "HH:mm:ss.SSS"
            formattedLine = text.hasPrefix("[DEBUG") ? text : "[\(df.string(from: Date()))] \(text)"
        } else {
            formattedLine = text
        }
        logs.append(PortalLogEntry(text: formattedLine))
        let maxLogs = debugModeEnabled ? 2000 : 300
        if logs.count > maxLogs {
            logs.removeFirst(logs.count - maxLogs)
        }

        if debugModeEnabled {
            let path = logFilePath
            let fm = FileManager.default
            if let attrs = try? fm.attributesOfItem(atPath: path),
               let sz = attrs[.size] as? Int64, sz > 2 * 1024 * 1024 {
                let bak = path + ".old"
                try? fm.removeItem(atPath: bak)
                try? fm.moveItem(atPath: path, toPath: bak)
            }
            if let data = (formattedLine + "\n").data(using: .utf8) {
                if fm.fileExists(atPath: path), let fh = FileHandle(forWritingAtPath: path) {
                    _ = try? fh.seekToEnd()
                    try? fh.write(contentsOf: data)
                    try? fh.close()
                } else {
                    try? data.write(to: URL(fileURLWithPath: path))
                }
            }
        }
    }

    public func clearLogs() {
        logs.removeAll()
    }

    public func copyLogs() {
        let content = logs.map(\.text).joined(separator: "\n")
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(content, forType: .string)
    }
}
