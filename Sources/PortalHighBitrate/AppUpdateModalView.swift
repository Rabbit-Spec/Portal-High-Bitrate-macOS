import SwiftUI
import AppKit

public struct AppUpdateModalView: View {
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject private var updater = AppUpdateManager.shared
    @ObservedObject private var lang = AppLanguageManager.shared
    let theme: LiquidGlassTheme
    let onClose: () -> Void

    public init(theme: LiquidGlassTheme, onClose: @escaping () -> Void) {
        self.theme = theme
        self.onClose = onClose
    }

    private var isDark: Bool {
        colorScheme == .dark
    }

    public var body: some View {
        let _ = lang.resolvedLanguage
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 14) {
                PortalAppIconView(size: 48, forcedColorScheme: colorScheme)

                VStack(alignment: .leading, spacing: 3) {
                    Text(L("软件版本更新", "Software Update"))
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(theme.primaryText)

                    Text(L("GitHub 开源仓库 · Rabbit-Spec/Portal-High-Bitrate-macOS", "GitHub Repository · Rabbit-Spec/Portal-High-Bitrate-macOS"))
                        .font(.system(size: 11.5, weight: .medium, design: .rounded))
                        .foregroundStyle(theme.secondaryText)
                }

                Spacer()

                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(theme.secondaryText)
                        .frame(width: 28, height: 28)
                        .background(
                            Circle()
                                .fill(isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.06))
                        )
                }
                .buttonStyle(.plain)
                .pointingHandOnHover()
            }
            .padding(.horizontal, 24)
            .padding(.top, 22)
            .padding(.bottom, 16)

            Divider()
                .overlay(theme.dividerColor.opacity(0.5))

            Group {
                switch updater.state {
                case .idle, .checking:
                    checkingView
                case .upToDate(let currentVersion, let checkedAt):
                    upToDateView(currentVersion: currentVersion, checkedAt: checkedAt)
                case .updateAvailable(let release):
                    updateAvailableView(release: release)
                case .downloading(let release, let progress, let downloadedMB, let totalMB):
                    downloadingView(release: release, progress: progress, downloadedMB: downloadedMB, totalMB: totalMB)
                case .installing(let release, let statusMessage):
                    installingView(release: release, statusMessage: statusMessage)
                case .failed(let message):
                    failedView(message: message)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(.easeInOut(duration: 0.22), value: updater.state.stateKey)
        }
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(isDark ? Color(red: 0.14, green: 0.15, blue: 0.18).opacity(0.97) : Color(red: 0.96, green: 0.97, blue: 0.98).opacity(0.98))
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(isDark ? Color.white.opacity(0.14) : Color.black.opacity(0.10), lineWidth: 0.9)
                )
                .shadow(color: Color.black.opacity(isDark ? 0.50 : 0.20), radius: 28, y: 12)
        )
    }

    private var checkingView: some View {
        VStack(spacing: 14) {
            Spacer()
            ProgressView()
                .controlSize(.regular)
                .scaleEffect(1.15)
            Text(L("正在连接 GitHub Releases 检查更新…", "Checking GitHub Releases for updates…"))
                .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                .foregroundStyle(theme.primaryText)
            Text(L("正在查询 Rabbit-Spec/Portal-High-Bitrate-macOS 最新版本标签",
                   "Querying latest release tag from Rabbit-Spec/Portal-High-Bitrate-macOS"))
                .font(.system(size: 11.5, weight: .medium, design: .rounded))
                .foregroundStyle(theme.secondaryText)
            Spacer()
        }
        .padding(24)
    }

    private func upToDateView(currentVersion: String, checkedAt: String) -> some View {
        VStack(spacing: 16) {
            Spacer()

            ZStack {
                Circle()
                    .fill(Color.green.opacity(0.14))
                    .frame(width: 64, height: 64)
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 32, weight: .semibold))
                    .foregroundStyle(Color(red: 0.25, green: 0.82, blue: 0.52))
            }

            VStack(spacing: 6) {
                Text(L("Portal High Bitrate 已是最新版本", "You're up to date"))
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(theme.primaryText)

                Text(L("当前运行版本 v\(currentVersion) · 检查时间 \(checkedAt)",
                       "Current version v\(currentVersion) · Checked \(checkedAt)"))
                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                    .foregroundStyle(theme.secondaryText)
            }

            Spacer()

            HStack(spacing: 12) {
                Button {
                    NSWorkspace.shared.open(AppUpdateManager.repoWebURL)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.up.right.square")
                            .font(.system(size: 12, weight: .semibold))
                        Text(L("访问 GitHub 仓库", "Open GitHub"))
                            .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                    }
                    .foregroundStyle(theme.primaryText)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(
                        Capsule()
                            .fill(isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.06))
                    )
                }
                .buttonStyle(.plain)
                .pointingHandOnHover()

                Button {
                    updater.checkForUpdates(userInitiated: false, forceRefresh: true)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.system(size: 12, weight: .bold))
                        Text(L("重新检查", "Check Again"))
                            .font(.system(size: 12.5, weight: .bold, design: .rounded))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 8)
                    .background(
                        Capsule()
                            .fill(LinearGradient(colors: [Color.cyan, Color.blue], startPoint: .leading, endPoint: .trailing))
                    )
                }
                .buttonStyle(.plain)
                .pointingHandOnHover()
            }
            .padding(.bottom, 22)
        }
        .padding(.horizontal, 24)
    }

    private func updateAvailableView(release: GitHubReleaseInfo) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(L("发现新版本 v\(release.version)", "Update Available: v\(release.version)"))
                            .font(.system(size: 15.5, weight: .bold, design: .rounded))
                            .foregroundStyle(theme.primaryText)

                        Text("NEW")
                            .font(.system(size: 10, weight: .heavy, design: .rounded))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(Color.cyan))
                    }

                    Text(L("当前版本 v\(AppEnvironmentInfo.version)  →  v\(release.version) · 发布于 \(release.publishedAt)",
                           "v\(AppEnvironmentInfo.version)  →  v\(release.version) · Released \(release.publishedAt)"))
                        .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(theme.secondaryText)
                }

                Spacer()

                if let sizeText = release.formattedSize {
                    Text(sizeText)
                        .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(theme.secondaryText)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(theme.pillFill))
                }
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isDark ? Color.cyan.opacity(0.10) : Color.cyan.opacity(0.08))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(Color.cyan.opacity(0.28), lineWidth: 0.8)
                    )
            )

            Text(L("更新日志 (Changelog)", "Release Notes"))
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(theme.secondaryText)

            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 8) {
                    if !release.title.isEmpty && release.title != release.tagName && release.title != "v\(release.version)" {
                        Text(release.title)
                            .font(.system(size: 13.5, weight: .bold, design: .rounded))
                            .foregroundStyle(theme.primaryText)
                            .padding(.bottom, 2)
                    }

                    ChangelogMarkdownView(
                        markdown: release.releaseNotes,
                        theme: theme,
                        isDark: isDark
                    )
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .textSelection(.enabled)
            }
            .frame(maxHeight: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(theme.studioCardFill)
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(theme.studioCardBorder, lineWidth: 0.8)
                    )
            )

            HStack(spacing: 12) {
                Button {
                    NSWorkspace.shared.open(release.htmlURL)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "safari")
                            .font(.system(size: 12, weight: .semibold))
                        Text(L("在 GitHub 中查看", "View on GitHub"))
                            .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                    }
                    .foregroundStyle(theme.primaryText)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(
                        Capsule()
                            .fill(isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.06))
                    )
                }
                .buttonStyle(.plain)
                .pointingHandOnHover()

                Spacer()

                Button {
                    withAnimation(.easeInOut(duration: 0.25)) {
                        updater.downloadAndInstall(release)
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.down.circle.fill")
                            .font(.system(size: 13, weight: .bold))
                        Text(L("立即下载并安装更新", "Download & Install"))
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 9)
                    .background(
                        Capsule()
                            .fill(LinearGradient(colors: [Color(red: 0.15, green: 0.72, blue: 0.88), Color(red: 0.18, green: 0.52, blue: 0.95)], startPoint: .leading, endPoint: .trailing))
                    )
                }
                .buttonStyle(.plain)
                .pointingHandOnHover()
            }
        }
        .padding(20)
    }

    private func downloadingView(release: GitHubReleaseInfo, progress: Double, downloadedMB: Double, totalMB: Double) -> some View {
        VStack(spacing: 18) {
            Spacer()

            Image(systemName: "arrow.down.doc.fill")
                .font(.system(size: 34, weight: .semibold))
                .foregroundStyle(.cyan)

            VStack(spacing: 6) {
                Text(L("正在下载 Portal High Bitrate v\(release.version)…", "Downloading Portal High Bitrate v\(release.version)…"))
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(theme.primaryText)

                Text(String(format: "%.1f MB / %.1f MB (%.0f%%)", downloadedMB, totalMB, progress * 100))
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .foregroundStyle(theme.secondaryText)
            }

            ProgressView(value: min(1.0, max(0.0, progress)))
                .progressViewStyle(.linear)
                .tint(.cyan)
                .frame(maxWidth: 360)

            Button {
                updater.cancelDownload()
            } label: {
                Text(L("取消下载", "Cancel Download"))
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(theme.secondaryText)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(theme.pillFill))
            }
            .buttonStyle(.plain)
            .pointingHandOnHover()

            Spacer()
        }
        .padding(24)
    }

    private func installingView(release: GitHubReleaseInfo, statusMessage: String) -> some View {
        VStack(spacing: 16) {
            Spacer()
            ProgressView()
                .controlSize(.regular)
                .scaleEffect(1.15)
            Text(L("正在安装 Portal High Bitrate v\(release.version)", "Installing Portal High Bitrate v\(release.version)"))
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundStyle(theme.primaryText)
            Text(statusMessage)
                .font(.system(size: 12.5, weight: .medium, design: .rounded))
                .foregroundStyle(theme.secondaryText)
            Spacer()
        }
        .padding(24)
    }

    private func failedView(message: String) -> some View {
        VStack(spacing: 16) {
            Spacer()

            ZStack {
                Circle()
                    .fill(Color.orange.opacity(0.15))
                    .frame(width: 60, height: 60)
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(.orange)
            }

            VStack(spacing: 6) {
                Text(L("检查或下载更新时遇到问题", "Update Error"))
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(theme.primaryText)

                Text(message)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(theme.secondaryText)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 420)
            }

            Spacer()

            HStack(spacing: 12) {
                Button {
                    NSWorkspace.shared.open(AppUpdateManager.releasesWebURL)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.up.right.square")
                            .font(.system(size: 12, weight: .semibold))
                        Text(L("前往 GitHub Releases 下载", "Open GitHub Releases"))
                            .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                    }
                    .foregroundStyle(theme.primaryText)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(
                        Capsule()
                            .fill(isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.06))
                    )
                }
                .buttonStyle(.plain)
                .pointingHandOnHover()

                Button {
                    updater.checkForUpdates(userInitiated: false, forceRefresh: true)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 12, weight: .bold))
                        Text(L("重试", "Retry"))
                            .font(.system(size: 12.5, weight: .bold, design: .rounded))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 8)
                    .background(
                        Capsule()
                            .fill(LinearGradient(colors: [Color.cyan, Color.blue], startPoint: .leading, endPoint: .trailing))
                    )
                }
                .buttonStyle(.plain)
                .pointingHandOnHover()
            }
            .padding(.bottom, 22)
        }
        .padding(.horizontal, 24)
    }
}

struct ChangelogMarkdownView: View {
    let markdown: String
    let theme: LiquidGlassTheme
    let isDark: Bool

    private enum MarkdownBlock: Identifiable {
        case heading(id: Int, level: Int, text: String)
        case bullet(id: Int, indentLevel: Int, text: String)
        case numbered(id: Int, indentLevel: Int, prefix: String, text: String)
        case quote(id: Int, text: String)
        case codeBlock(id: Int, code: String)
        case divider(id: Int)
        case paragraph(id: Int, text: String)

        var id: Int {
            switch self {
            case .heading(let id, _, _),
                 .bullet(let id, _, _),
                 .numbered(let id, _, _, _),
                 .quote(let id, _),
                 .codeBlock(let id, _),
                 .divider(let id),
                 .paragraph(let id, _):
                return id
            }
        }
    }

    private var parsedBlocks: [MarkdownBlock] {
        let normalized = markdown
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        let rawLines = normalized.components(separatedBy: "\n")

        var blocks: [MarkdownBlock] = []
        var inCodeBlock = false
        var codeBuffer: [String] = []
        var nextId = 0

        for line in rawLines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            if trimmed.hasPrefix("```") {
                if inCodeBlock {
                    nextId += 1
                    blocks.append(.codeBlock(id: nextId, code: codeBuffer.joined(separator: "\n")))
                    codeBuffer.removeAll()
                    inCodeBlock = false
                } else {
                    inCodeBlock = true
                }
                continue
            }

            if inCodeBlock {
                codeBuffer.append(line)
                continue
            }

            if trimmed.isEmpty {
                continue
            }

            if trimmed == "---" || trimmed == "***" || trimmed == "___" {
                nextId += 1
                blocks.append(.divider(id: nextId))
                continue
            }

            if trimmed.hasPrefix("#") {
                var level = 0
                for ch in trimmed {
                    if ch == "#" {
                        level += 1
                    } else {
                        break
                    }
                }
                let rest = String(trimmed.dropFirst(level)).trimmingCharacters(in: .whitespaces)
                if !rest.isEmpty && level <= 6 {
                    nextId += 1
                    blocks.append(.heading(id: nextId, level: level, text: rest))
                    continue
                }
            }

            var leadingSpaces = 0
            for ch in line {
                if ch == " " {
                    leadingSpaces += 1
                } else if ch == "\t" {
                    leadingSpaces += 2
                } else {
                    break
                }
            }
            let indentLevel = min(3, leadingSpaces / 2)

            if let bulletContent = Self.extractBulletContent(from: trimmed) {
                nextId += 1
                blocks.append(.bullet(id: nextId, indentLevel: indentLevel, text: bulletContent))
                continue
            }

            if let (numPrefix, numContent) = Self.extractNumberedContent(from: trimmed) {
                nextId += 1
                blocks.append(.numbered(id: nextId, indentLevel: indentLevel, prefix: numPrefix, text: numContent))
                continue
            }

            if trimmed.hasPrefix(">") {
                let quoteText = String(trimmed.dropFirst()).trimmingCharacters(in: .whitespaces)
                if !quoteText.isEmpty {
                    nextId += 1
                    blocks.append(.quote(id: nextId, text: quoteText))
                    continue
                }
            }

            nextId += 1
            blocks.append(.paragraph(id: nextId, text: trimmed))
        }

        if !codeBuffer.isEmpty {
            nextId += 1
            blocks.append(.codeBlock(id: nextId, code: codeBuffer.joined(separator: "\n")))
        }

        return blocks
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            ForEach(parsedBlocks) { block in
                switch block {
                case .heading(_, let level, let text):
                    renderHeading(level: level, text: text)
                case .bullet(_, let indentLevel, let text):
                    renderBullet(indentLevel: indentLevel, text: text)
                case .numbered(_, let indentLevel, let prefix, let text):
                    renderNumbered(indentLevel: indentLevel, prefix: prefix, text: text)
                case .quote(_, let text):
                    renderQuote(text: text)
                case .codeBlock(_, let code):
                    renderCodeBlock(code: code)
                case .divider:
                    Divider()
                        .overlay(theme.dividerColor.opacity(0.6))
                        .padding(.vertical, 4)
                case .paragraph(_, let text):
                    renderInlineMarkdown(text, baseFontSize: 12.5, defaultWeight: .regular)
                        .lineSpacing(3.5)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    @ViewBuilder
    private func renderHeading(level: Int, text: String) -> some View {
        let fontSize: CGFloat = level == 1 ? 14.5 : (level == 2 ? 13.5 : 12.8)
        VStack(alignment: .leading, spacing: 4) {
            renderInlineMarkdown(text, baseFontSize: fontSize, defaultWeight: .bold)
                .foregroundStyle(theme.primaryText)
        }
        .padding(.top, level <= 2 ? 6 : 3)
        .padding(.bottom, 1)
    }

    @ViewBuilder
    private func renderBullet(indentLevel: Int, text: String) -> some View {
        let isTopLevel = indentLevel == 0
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            Text(isTopLevel ? "•" : "◦")
                .font(.system(size: isTopLevel ? 13 : 12, weight: .bold, design: .rounded))
                .foregroundStyle(isTopLevel ? Color.cyan : theme.secondaryText)

            renderInlineMarkdown(
                text,
                baseFontSize: isTopLevel ? 12.5 : 12.0,
                defaultWeight: .regular,
                secondaryLevel: !isTopLevel
            )
            .lineSpacing(3)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.leading, CGFloat(indentLevel) * 15)
    }

    @ViewBuilder
    private func renderNumbered(indentLevel: Int, prefix: String, text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(prefix)
                .font(.system(size: 12, weight: .bold, design: .monospaced))
                .foregroundStyle(Color.cyan)

            renderInlineMarkdown(text, baseFontSize: 12.5, defaultWeight: .regular)
                .lineSpacing(3)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.leading, CGFloat(indentLevel) * 15)
    }

    @ViewBuilder
    private func renderQuote(text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                .fill(Color.cyan.opacity(0.75))
                .frame(width: 3)

            renderInlineMarkdown(text, baseFontSize: 12.0, defaultWeight: .regular, secondaryLevel: true)
                .lineSpacing(3)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 3)
        .padding(.horizontal, 6)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(isDark ? Color.white.opacity(0.04) : Color.black.opacity(0.03))
        )
    }

    @ViewBuilder
    private func renderCodeBlock(code: String) -> some View {
        Text(code)
            .font(.system(size: 11.5, weight: .medium, design: .monospaced))
            .foregroundStyle(theme.primaryText.opacity(0.92))
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isDark ? Color.black.opacity(0.28) : Color.black.opacity(0.05))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(theme.cardBorder, lineWidth: 0.6)
                    )
            )
    }

    private func renderInlineMarkdown(
        _ rawText: String,
        baseFontSize: CGFloat,
        defaultWeight: Font.Weight = .regular,
        secondaryLevel: Bool = false
    ) -> Text {
        let baseColor = secondaryLevel ? theme.primaryText.opacity(0.84) : theme.primaryText.opacity(0.94)
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)

        if var attributed = try? AttributedString(markdown: rawText, options: options) {
            for run in attributed.runs {
                let intent = run.inlinePresentationIntent ?? []
                if intent.contains(.code) {
                    attributed[run.range].font = .system(size: baseFontSize - 0.5, weight: .semibold, design: .monospaced)
                    attributed[run.range].foregroundColor = isDark
                        ? Color(red: 0.36, green: 0.88, blue: 0.98)
                        : Color(red: 0.04, green: 0.48, blue: 0.72)
                    attributed[run.range].backgroundColor = isDark
                        ? Color.cyan.opacity(0.16)
                        : Color.cyan.opacity(0.11)
                } else if intent.contains(.stronglyEmphasized) {
                    attributed[run.range].font = .system(size: baseFontSize, weight: .bold, design: .rounded)
                    attributed[run.range].foregroundColor = theme.primaryText
                } else if intent.contains(.emphasized) {
                    attributed[run.range].font = .system(size: baseFontSize, weight: defaultWeight, design: .rounded).italic()
                    attributed[run.range].foregroundColor = baseColor
                } else {
                    attributed[run.range].font = .system(size: baseFontSize, weight: defaultWeight, design: .rounded)
                    attributed[run.range].foregroundColor = baseColor
                }
            }
            return Text(attributed)
        }

        return Text(rawText)
            .font(.system(size: baseFontSize, weight: defaultWeight, design: .rounded))
            .foregroundColor(baseColor)
    }

    private static func extractBulletContent(from trimmed: String) -> String? {
        for prefix in ["- ", "* ", "+ ", "• "] {
            if trimmed.hasPrefix(prefix) {
                let content = String(trimmed.dropFirst(prefix.count)).trimmingCharacters(in: .whitespaces)
                return content.isEmpty ? nil : content
            }
        }
        return nil
    }

    private static func extractNumberedContent(from trimmed: String) -> (String, String)? {
        guard let dotIndex = trimmed.firstIndex(of: ".") else { return nil }
        let numberPart = trimmed[..<dotIndex]
        guard !numberPart.isEmpty, numberPart.count <= 3, numberPart.allSatisfy(\.isNumber) else {
            return nil
        }
        let afterDot = trimmed[trimmed.index(after: dotIndex)...]
        guard afterDot.first == " " else { return nil }
        let content = String(afterDot).trimmingCharacters(in: .whitespaces)
        guard !content.isEmpty else { return nil }
        return ("\(numberPart).", content)
    }
}
