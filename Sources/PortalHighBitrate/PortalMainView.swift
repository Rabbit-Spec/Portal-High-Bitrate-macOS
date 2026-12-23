import SwiftUI
import AppKit

public enum AppTab: String, CaseIterable, Identifiable {
    case booster = "booster"
    case diagnostics = "diagnostics"
    case about = "about"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .booster: return L("串流增强", "Booster")
        case .diagnostics: return L("连接诊断", "Diagnostics")
        case .about: return L("关于应用", "About")
        }
    }
}

private struct LogContentHeightPreferenceKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

public struct PortalMainView: View {
    @ObservedObject private var manager = PortalRelayManager.shared
    @ObservedObject private var updater = AppUpdateManager.shared
    @ObservedObject private var lang = AppLanguageManager.shared
    @ObservedObject var navState: AppNavigationState
    @Environment(\.colorScheme) private var colorScheme
    @State private var isLanguageMenuPresented = false

    private var theme: LiquidGlassTheme {
        LiquidGlassTheme(colorScheme: colorScheme)
    }

    public init(navState: AppNavigationState = .shared) {
        self.navState = navState
    }

    public var body: some View {
        let _ = lang.resolvedLanguage
        GeometryReader { windowGeo in
            let baseW: CGFloat = 1200
            let baseH: CGFloat = 822
            let actualW = max(baseW, windowGeo.size.width)
            let actualH = max(baseH, windowGeo.size.height)
            let scale = max(1.0, min(actualW / baseW, actualH / baseH))
            let logicalW = max(baseW, actualW / scale)
            let logicalH = max(baseH, actualH / scale)
            let contentW = max(1152, logicalW - 48)
            let contentH = max(684, logicalH - 79 - 59)

            ZStack {
                WindowLiquidBackdrop(theme: theme)
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    topNavigationBar

                    ZStack(alignment: .top) {
                        switch navState.selectedTab {
                        case .about:
                            AboutPortalView(theme: theme)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                        case .diagnostics:
                            PortalDiagnosticsSheetView(manager: manager, theme: theme, contentW: contentW, contentH: contentH)
                                .frame(width: contentW, height: contentH)
                                .padding(.horizontal, 24)
                                .padding(.top, 35)
                                .padding(.bottom, 24)
                        case .booster:
                            boosterWorkstation(contentW: contentW, contentH: contentH)
                                .frame(width: contentW, height: contentH)
                                .padding(.horizontal, 24)
                                .padding(.top, 35)
                                .padding(.bottom, 24)
                        }
                    }
                    .frame(width: logicalW, height: logicalH - 79, alignment: .top)
                }
                .frame(width: logicalW, height: logicalH, alignment: .top)
                .ignoresSafeArea(edges: .top)

                if navState.isUpdateModalPresented {
                    updateModalOverlay
                }
            }
            .frame(width: logicalW, height: logicalH)
            .scaleEffect(scale, anchor: .center)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        }
        .ignoresSafeArea()
        .onAppear {
            DispatchQueue.main.async {
                manager.detectInterfaces()
            }
        }
    }

    // MARK: - 顶部导航栏（对齐 SysPulse MainStudioWindowView）

    private var topNavigationBar: some View {
        let tabs = AppTab.allCases
        let tabWidth: CGFloat = 104
        let tabHeight: CGFloat = 36
        let tabSpacing: CGFloat = 6
        let itemPitch = tabWidth + tabSpacing
        let selectedIndex = tabs.firstIndex(of: navState.selectedTab) ?? 0
        let sliderX = CGFloat(selectedIndex) * itemPitch

        return ZStack {
            HStack(spacing: 0) {
                Button {
                    navState.isIconMenuPresented.toggle()
                } label: {
                    PortalAppIconView(size: 30, forcedColorScheme: colorScheme, isCircle: true)
                        .frame(width: 32, height: 32)
                        .background(
                            Circle()
                                .fill(colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.05))
                        )
                        .overlay(
                            Circle()
                                .strokeBorder(colorScheme == .dark ? Color.white.opacity(0.18) : Color.black.opacity(0.08), lineWidth: 0.6)
                        )
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .pointingHandOnHover()
                .popover(isPresented: $navState.isIconMenuPresented, arrowEdge: .bottom) {
                    appIconDropdownMenu
                }
                .padding(.leading, 3)

                Spacer()
                    .frame(width: 14)

                HStack(spacing: tabSpacing) {
                    ForEach(tabs) { tab in
                        let isSelected = (navState.selectedTab == tab)
                        let isHovered = (navState.hoveredTopTab == tab && !isSelected)
                        Button {
                            withAnimation(.spring(response: 0.34, dampingFraction: 0.74)) {
                                navState.selectedTab = tab
                            }
                        } label: {
                            ZStack {
                                if isHovered {
                                    Capsule(style: .continuous)
                                        .fill(colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.05))
                                        .transition(.opacity)
                                }

                                Text(tab.title)
                                    .font(.system(size: 13.5, weight: isSelected ? .bold : .medium, design: .rounded))
                                    .lineLimit(1)
                                    .foregroundStyle(
                                        isSelected
                                            ? (colorScheme == .dark ? Color.white : Color(red: 0.05, green: 0.18, blue: 0.36))
                                            : theme.primaryText.opacity(0.76)
                                    )
                            }
                            .frame(width: tabWidth, height: tabHeight)
                            .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .pointingHandOnHover()
                        .onHover { hovering in
                            withAnimation(.easeOut(duration: 0.15)) {
                                if hovering {
                                    navState.hoveredTopTab = tab
                                } else if navState.hoveredTopTab == tab {
                                    navState.hoveredTopTab = nil
                                }
                            }
                        }
                    }
                }
                .background(alignment: .leading) {
                    Capsule(style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: colorScheme == .dark
                                    ? [
                                        Color(red: 0.34, green: 0.56, blue: 0.88).opacity(0.42),
                                        Color(red: 0.16, green: 0.28, blue: 0.48).opacity(0.36)
                                    ]
                                    : [
                                        Color(red: 0.95, green: 0.98, blue: 1.00).opacity(0.92),
                                        Color(red: 0.85, green: 0.91, blue: 0.99).opacity(0.86)
                                    ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .overlay(
                            Capsule(style: .continuous)
                                .strokeBorder(
                                    LinearGradient(
                                        colors: colorScheme == .dark
                                            ? [
                                                Color.white.opacity(0.55),
                                                Color(red: 0.32, green: 0.62, blue: 1.00).opacity(0.28)
                                            ]
                                            : [
                                                Color.white.opacity(0.94),
                                                Color(red: 0.12, green: 0.42, blue: 0.82).opacity(0.24)
                                            ],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    ),
                                    lineWidth: 0.75
                                )
                        )
                        .frame(width: tabWidth, height: tabHeight)
                        .offset(x: sliderX)
                        .animation(.spring(response: 0.34, dampingFraction: 0.74), value: sliderX)
                }
                .padding(.trailing, 2)
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 4)
            .background(
                Capsule(style: .continuous)
                    .fill(theme.studioCardFill)
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(theme.studioCardBorder, lineWidth: 0.8)
            )

            HStack(spacing: 8) {
                Spacer()

                Button {
                    isLanguageMenuPresented.toggle()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "globe")
                            .font(.system(size: 10.5, weight: .semibold))
                        Text(lang.resolvedLanguage.shortPillLabel)
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                        Image(systemName: "chevron.down")
                            .font(.system(size: 8.5, weight: .bold))
                            .opacity(0.75)
                    }
                    .foregroundStyle(theme.secondaryText)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(
                        Capsule(style: .continuous)
                            .fill(colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.05))
                    )
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(colorScheme == .dark ? Color.white.opacity(0.15) : Color.black.opacity(0.08), lineWidth: 0.7)
                    )
                }
                .buttonStyle(.plain)
                .pointingHandOnHover()
                .help(L("切换界面语言", "Switch display language"))
                .popover(isPresented: $isLanguageMenuPresented, arrowEdge: .bottom) {
                    languageDropdownMenu
                }

                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        updater.checkForUpdates(userInitiated: true)
                    }
                } label: {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(updater.hasUpdateAvailable ? Color.cyan : Color.green)
                            .frame(width: 6, height: 6)
                        Text(updater.hasUpdateAvailable ? "\(AppEnvironmentInfo.versionDisplay) · \(L("有更新", "Update"))" : AppEnvironmentInfo.versionDisplay)
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundStyle(updater.hasUpdateAvailable ? Color.cyan : theme.secondaryText)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(
                        Capsule(style: .continuous)
                            .fill(
                                updater.hasUpdateAvailable
                                    ? Color.cyan.opacity(colorScheme == .dark ? 0.18 : 0.12)
                                    : (colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.05))
                            )
                    )
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(
                                updater.hasUpdateAvailable
                                    ? Color.cyan.opacity(0.45)
                                    : (colorScheme == .dark ? Color.white.opacity(0.15) : Color.black.opacity(0.08)),
                                lineWidth: 0.7
                            )
                    )
                }
                .buttonStyle(.plain)
                .pointingHandOnHover()
                .help(L("点击检查 GitHub 最新版本更新", "Check GitHub for the latest release"))
                .padding(.trailing, 24)
            }
        }
        .frame(height: 44)
        .padding(.top, 35)
        .padding(.horizontal, 8)
    }

    private var updateModalOverlay: some View {
        ZStack {
            Color.black.opacity(colorScheme == .dark ? 0.60 : 0.38)
                .ignoresSafeArea()
                .onTapGesture {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        navState.closeUpdateModal()
                    }
                }

            AppUpdateModalView(
                theme: theme,
                onClose: {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        navState.closeUpdateModal()
                    }
                }
            )
            .frame(width: 540, height: 480)
        }
    }

    private var languageDropdownMenu: some View {
        VStack(alignment: .leading, spacing: 3) {
            ForEach(AppLanguagePreference.allCases) { option in
                Button {
                    lang.preference = option
                    isLanguageMenuPresented = false
                } label: {
                    HStack(spacing: 8) {
                        Text(option.menuTitle)
                            .font(.system(size: 13, weight: lang.preference == option ? .semibold : .medium, design: .rounded))
                            .foregroundStyle(theme.primaryText)
                        Spacer()
                        if lang.preference == option {
                            Image(systemName: "checkmark")
                                .font(.system(size: 11.5, weight: .bold))
                                .foregroundStyle(.cyan)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .pointingHandOnHover()
            }
        }
        .padding(6)
        .frame(width: 152)
    }

    private var appIconDropdownMenu: some View {
        VStack(alignment: .leading, spacing: 3) {
            iconMenuRow(icon: "arrow.triangle.2.circlepath", title: L("检查更新", "Check Updates")) {
                navState.isIconMenuPresented = false
                updater.checkForUpdates(userInitiated: true)
            }
            iconMenuRow(icon: "stethoscope", title: L("连接诊断", "Diagnostics")) {
                navState.isIconMenuPresented = false
                withAnimation(.spring(response: 0.34, dampingFraction: 0.74)) {
                    navState.isUpdateModalPresented = false
                    navState.selectedTab = .diagnostics
                }
            }
            iconMenuRow(icon: "folder.fill", title: L("打开模块目录", "Open Data Folder")) {
                navState.isIconMenuPresented = false
                manager.openPluginFolder()
            }
            iconMenuRow(icon: "arrow.clockwise", title: L("重载配置", "Reload Config")) {
                navState.isIconMenuPresented = false
                manager.reloadPlugin()
            }

            Divider()
                .padding(.vertical, 2)

            iconMenuRow(icon: "info.circle", title: L("关于应用", "About")) {
                navState.isIconMenuPresented = false
                withAnimation(.spring(response: 0.34, dampingFraction: 0.74)) {
                    navState.isUpdateModalPresented = false
                    navState.selectedTab = .about
                }
            }
            iconMenuRow(icon: "power", title: L("退出应用", "Quit")) {
                navState.isIconMenuPresented = false
                NSApplication.shared.terminate(nil)
            }
        }
        .padding(6)
        .frame(width: 190)
    }

    private func iconMenuRow(icon: String, title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                    .frame(width: 20)
                    .foregroundStyle(.cyan)
                Text(title)
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(theme.primaryText)
                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .pointingHandOnHover()
    }

    // MARK: - 工作台主区（对齐 SysPulse PluginsDashboardView PS Portal 工作台）

    private func boosterWorkstation(contentW: CGFloat, contentH: CGFloat) -> some View {
        VStack(spacing: 12) {
            portalHeroHeaderCard
                .frame(width: contentW)

            HStack(alignment: .top, spacing: 12) {
                portalConfigLeftCard
                    .frame(width: round(contentW * 0.56))
                    .frame(maxHeight: .infinity, alignment: .topLeading)

                liveLogCard
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            .frame(width: contentW)
            .frame(maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(width: contentW)
        .frame(maxHeight: .infinity, alignment: .topLeading)
    }

    // MARK: - PS Portal 顶部一体化控制条 & 左侧配置卡

    private var portalHeroHeaderCard: some View {
        VStack(spacing: 12) {
            HStack(alignment: .center, spacing: 14) {
                PortalAppIconView(size: 52, forcedColorScheme: colorScheme)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(L("PS Portal 串流画质增强", "PS Portal Bitrate Booster"))
                            .font(.system(size: 17, weight: .bold, design: .rounded))
                            .foregroundStyle(theme.primaryText)
                            .lineLimit(1)

                        Text("v\(manager.pluginVersion)")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundStyle(Color.blue)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(Color.blue.opacity(0.12)))
                            .fixedSize(horizontal: true, vertical: false)

                        if manager.engineState != .disabled {
                            statusBadgeView
                                .fixedSize(horizontal: true, vertical: false)
                        }

                        Button {
                            if let url = URL(string: manager.pluginRepo) {
                                NSWorkspace.shared.open(url)
                            }
                        } label: {
                            HStack(spacing: 3) {
                                Text("GitHub · atameric")
                                Image(systemName: "arrow.up.right")
                                    .font(.system(size: 9.5, weight: .bold))
                            }
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(theme.secondaryText)
                            .lineLimit(1)
                        }
                        .buttonStyle(.plain)
                        .pointingHandOnHover()
                        .help(L("atameric/ps5-portal-high-bitrate · 在浏览器打开上游项目", "atameric/ps5-portal-high-bitrate · Open upstream project in browser"))
                    }

                    HStack(spacing: 6) {
                        Image(systemName: manager.isStreamActive ? "sparkles" : (manager.autoWatchEnabled ? "eye.fill" : "checkmark.shield.fill"))
                            .font(.system(size: 11))
                            .foregroundStyle(manager.isStreamActive ? Color.green : Color.blue)
                        Text(manager.engineState.subtitle(bitrateTag: manager.targetBitrate.shortTag))
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(theme.primaryText.opacity(0.88))
                            .lineLimit(1)
                    }
                }
                .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)

                HStack(spacing: 10) {
                    Toggle(isOn: Binding(
                        get: { manager.debugModeEnabled },
                        set: { manager.setDebugModeEnabled($0) }
                    )) {
                        HStack(spacing: 4) {
                            Image(systemName: "ladybug.fill")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(manager.debugModeEnabled ? Color.orange : theme.secondaryText)
                            Text("Debug")
                                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                .foregroundStyle(manager.debugModeEnabled ? Color.orange : theme.primaryText)
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                        }
                    }
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .fixedSize(horizontal: true, vertical: false)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(
                        Capsule()
                            .fill(manager.debugModeEnabled ? Color.orange.opacity(0.14) : (colorScheme == .dark ? Color.white.opacity(0.06) : Color.black.opacity(0.04)))
                            .overlay(Capsule().strokeBorder(manager.debugModeEnabled ? Color.orange.opacity(0.42) : theme.studioCardBorder, lineWidth: 0.8))
                    )
                    .help(L("开启后记录 ARP、分片重组与 UDP/9296 握手日志，并写入 ~/Library/Logs/Portal-High-Bitrate/psportal.log",
                            "Logs ARP, fragmentation, and UDP/9296 handshake details to ~/Library/Logs/Portal-High-Bitrate/psportal.log"))

                    Toggle(isOn: Binding(
                        get: { manager.autoWatchEnabled },
                        set: { manager.setAutoWatchEnabled($0) }
                    )) {
                        HStack(spacing: 5) {
                            Image(systemName: "bolt.badge.automatic")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(manager.autoWatchEnabled ? Color.blue : theme.secondaryText)
                            Text(L("自动增强", "Auto-Watch"))
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(manager.autoWatchEnabled ? Color.blue : theme.primaryText)
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                        }
                    }
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .fixedSize(horizontal: true, vertical: false)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(
                        Capsule()
                            .fill(manager.autoWatchEnabled ? Color.blue.opacity(0.12) : (colorScheme == .dark ? Color.white.opacity(0.06) : Color.black.opacity(0.04)))
                            .overlay(Capsule().strokeBorder(manager.autoWatchEnabled ? Color.blue.opacity(0.35) : theme.studioCardBorder, lineWidth: 0.8))
                    )
                    .help(L("开启后后台通过只读 BPF 监听连接活动，Portal 连接 PS5 时自动改写码率",
                            "Monitors LAN connections via read-only BPF and patches bitrate automatically when Portal connects"))

                    if case .enhancingActive = manager.engineState {
                        Button {
                            manager.endEnhancementSession(reason: L("用户手动结束当前会话状态", "Session ended manually by user"))
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "checkmark.circle")
                                    .font(.system(size: 11.5))
                                Text(L("结束会话", "End Session"))
                                    .font(.system(size: 12, weight: .medium))
                                    .lineLimit(1)
                                    .fixedSize(horizontal: true, vertical: false)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .background(
                                Capsule()
                                    .fill(Color.green.opacity(0.14))
                                    .overlay(Capsule().strokeBorder(Color.green.opacity(0.35), lineWidth: 0.8))
                            )
                            .foregroundStyle(Color.green)
                        }
                        .buttonStyle(.plain)
                        .pointingHandOnHover()
                    }

                    Button {
                        manager.restoreNetworkDirect()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "arrow.uturn.backward.circle")
                                .font(.system(size: 12))
                            Text(L("恢复直连", "Restore Direct"))
                                .font(.system(size: 12, weight: .medium))
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(
                            Capsule()
                                .fill(colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.05))
                                .overlay(Capsule().strokeBorder(theme.studioCardBorder, lineWidth: 0.8))
                        )
                        .foregroundStyle(theme.secondaryText)
                    }
                    .buttonStyle(.plain)
                    .pointingHandOnHover()
                    .disabled(manager.isRunning || manager.isStopping)
                    .help(L("异常退出后若设备无法通信，点此清理 ARP 缓存并恢复直连",
                            "Clears ARP cache and restores direct communication if devices stop talking after an unexpected exit"))

                    Button {
                        if manager.isRunning {
                            if manager.autoWatchEnabled {
                                manager.setAutoWatchEnabled(false)
                            } else {
                                manager.stopRelay()
                            }
                        } else {
                            manager.startRelay()
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: manager.isRunning ? "stop.fill" : "play.fill")
                                .font(.system(size: 13, weight: .bold))
                            Text(manager.isStopping ? L("停止中...", "Stopping...") : (manager.isRunning ? (manager.autoWatchEnabled ? L("停止监听", "Stop Watch") : L("停止增强", "Stop Booster")) : L("启动画质增强", "Start Booster")))
                                .font(.system(size: 13.5, weight: .bold, design: .rounded))
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                        }
                        .padding(.horizontal, 18)
                        .padding(.vertical, 9)
                        .background(
                            Capsule()
                                .fill(
                                    manager.isRunning
                                        ? Color.red.opacity(manager.isStopping ? 0.5 : 0.85)
                                        : (colorScheme == .dark ? Color.white : Color(white: 0.15))
                                )
                        )
                        .foregroundStyle(
                            manager.isRunning
                                ? Color.white
                                : (colorScheme == .dark ? Color.black : Color.white)
                        )
                    }
                    .buttonStyle(.plain)
                    .pointingHandOnHover()
                    .disabled(manager.isStopping)
                }
                .fixedSize(horizontal: true, vertical: false)
                .layoutPriority(1)
            }

            if let errorText = manager.lastError {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(Color.orange)
                    Text(errorText)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(theme.primaryText)
                    Spacer()
                    Button {
                        manager.lastError = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(theme.secondaryText)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.orange.opacity(colorScheme == .dark ? 0.14 : 0.10))
                        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.orange.opacity(0.35), lineWidth: 0.8))
                )
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(theme.studioCardFill)
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(theme.studioCardBorder, lineWidth: 0.8))
        )
    }

    private var portalConfigLeftCard: some View {
        VStack(spacing: 12) {
            portalBitrateCard
            portalNetworkIPCard
            portalSleepCard
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var portalBitrateCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(spacing: 8) {
                Text(L("目标码率与运行模式", "Target Bitrate & Mode"))
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(theme.primaryText)
                Spacer()
                Text(L("所选为码率上限，实际码率随画面动态调节", "Selected value is a cap; actual bitrate adapts dynamically"))
                    .font(.system(size: 11))
                    .foregroundStyle(theme.secondaryText.opacity(0.85))
                    .lineLimit(1)
            }

            HStack(spacing: 8) {
                ForEach(BitrateProfile.allCases) { profile in
                    bitrateOptionButton(profile)
                }
            }

            Divider()
                .opacity(0.2)

            HStack(spacing: 10) {
                Text(L("运行模式", "Relay Mode"))
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(theme.primaryText.opacity(0.9))
                    .fixedSize(horizontal: true, vertical: false)

                StudioSegmentedTrack {
                    ForEach(PortalRelayMode.allCases) { mode in
                        StudioSegmentPill(
                            title: mode.title,
                            isSelected: manager.relayMode == mode,
                            accentColor: .blue,
                            size: .regular,
                            isDisabled: manager.isRunning
                        ) {
                            manager.setRelayMode(mode)
                        }
                        .help(mode.subtitle)
                    }
                }

                Text(manager.relayMode.subtitle)
                    .font(.system(size: 11.5))
                    .foregroundStyle(theme.secondaryText.opacity(0.85))
                    .lineLimit(1)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(theme.studioCardFill)
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(theme.studioCardBorder, lineWidth: 0.8))
        )
    }

    private func bitrateOptionButton(_ profile: BitrateProfile) -> some View {
        let isSelected = manager.targetBitrate == profile
        let selectedFg: Color = .white
        let selectedBg: Color = Color.blue.opacity(colorScheme == .dark ? 0.88 : 0.94)
        let unselectedBg: Color = colorScheme == .dark ? Color.white.opacity(0.06) : Color.black.opacity(0.045)
        let borderColor: Color = isSelected ? Color.clear : theme.studioCardBorder

        return Button {
            withAnimation(.easeInOut(duration: 0.15)) {
                manager.setTargetBitrate(profile)
            }
        } label: {
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(profile.displayTitle)
                        .font(.system(size: 13.5, weight: isSelected ? .bold : .semibold, design: .rounded))
                        .foregroundStyle(isSelected ? selectedFg : theme.primaryText)
                    Spacer()
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 12.5))
                            .foregroundStyle(selectedFg)
                    }
                }
                Text(profile.description)
                    .font(.system(size: 10.5))
                    .foregroundStyle(isSelected ? selectedFg.opacity(0.85) : theme.secondaryText)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 70, maxHeight: 70, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isSelected ? selectedBg : unselectedBg)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(borderColor, lineWidth: 0.6)
                    )
            )
        }
        .buttonStyle(.plain)
        .pointingHandOnHover()
        .disabled(manager.isStopping || (manager.isRunning && manager.engineState != .autoWatching))
    }

    private var portalNetworkIPCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                Text(L("网络接口与设备 IP", "Network Interface & Device IPs"))
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(theme.primaryText)

                Spacer()

                HStack(spacing: 8) {
                    Button {
                        manager.detectInterfaces()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 10.5, weight: .semibold))
                            Text(L("刷新网卡", "Refresh"))
                                .font(.system(size: 11, weight: .medium))
                        }
                        .foregroundStyle(theme.secondaryText)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(theme.pillFill))
                    }
                    .buttonStyle(.plain)
                    .pointingHandOnHover()

                    if manager.hasUnsavedIPChanges {
                        Button {
                            withAnimation(.easeInOut(duration: 0.15)) {
                                manager.saveNetworkIPConfig()
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "square.and.arrow.down")
                                    .font(.system(size: 10.5, weight: .semibold))
                                Text(L("保存配置", "Save"))
                                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(
                                Capsule()
                                    .fill(Color.blue.opacity(colorScheme == .dark ? 0.88 : 0.94))
                            )
                        }
                        .buttonStyle(.plain)
                        .pointingHandOnHover()
                        .disabled(manager.isRunning)
                    } else {
                        HStack(spacing: 4) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 10.5, weight: .semibold))
                            Text(L("配置已保存", "Saved"))
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                        }
                        .foregroundStyle(Color.green)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(
                            Capsule()
                                .fill(Color.green.opacity(0.13))
                                .overlay(Capsule().strokeBorder(Color.green.opacity(0.30), lineWidth: 0.7))
                        )
                    }
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(L("网卡接口", "Interface"))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(theme.secondaryText)

                activeInterfaceSelector(
                    activeInterfaces: manager.activeInterfaces,
                    selectedInterface: manager.selectedInterface,
                    selectedInfo: manager.selectedInterfaceInfo,
                    disabled: manager.isStopping || (manager.isRunning && manager.engineState != .autoWatching),
                    width: nil,
                    expandWidth: true,
                    useCardStyle: false,
                    controlHeight: 40,
                    fontSize: 13,
                    horizontalPadding: 12,
                    verticalPadding: 8.5,
                    dotSize: 7,
                    controlCornerRadius: 10,
                    onSelect: { manager.selectInterface($0) },
                    onRefresh: { manager.detectInterfaces() }
                )
            }

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 4) {
                        Image(systemName: "tv.fill")
                            .font(.system(size: 11))
                        Text(L("PS5 IP (必填)", "PS5 IP (Required)"))
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundStyle(Color.blue)

                    TextField(L("例如 192.168.1.50", "e.g. 192.168.1.50"), text: $manager.ps5IP)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13, weight: .medium, design: .monospaced))
                        .foregroundStyle(Color.blue)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8.5)
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(Color.blue.opacity(colorScheme == .dark ? 0.12 : 0.08))
                                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Color.blue.opacity(0.35), lineWidth: 0.8))
                        )
                        .disabled(manager.isRunning)
                }

                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 4) {
                        Image(systemName: "gamecontroller.fill")
                            .font(.system(size: 11))
                        Text(L("PS Portal IP (必填)", "PS Portal IP (Required)"))
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundStyle(Color.indigo)

                    TextField(L("例如 192.168.1.107", "e.g. 192.168.1.107"), text: $manager.portalIP)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13, weight: .medium, design: .monospaced))
                        .foregroundStyle(Color.indigo)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8.5)
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(Color.indigo.opacity(colorScheme == .dark ? 0.12 : 0.08))
                                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Color.indigo.opacity(0.35), lineWidth: 0.8))
                        )
                        .disabled(manager.isRunning)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(theme.studioCardFill)
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(theme.studioCardBorder, lineWidth: 0.8))
        )
    }

    private var portalSleepCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            portalSleepPreventionCardSection
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(theme.studioCardFill)
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(theme.studioCardBorder, lineWidth: 0.8))
        )
    }

    private var portalSleepPreventionCardSection: some View {
        VStack(alignment: .leading, spacing: manager.isMacLaptop ? 10 : 14) {
            HStack(spacing: 10) {
                Toggle(isOn: Binding(
                    get: { manager.preventSleepInAutoWatch },
                    set: { manager.setPreventSleepInAutoWatch($0) }
                )) {
                    HStack(spacing: 6) {
                        Image(systemName: "cup.and.saucer.fill")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(manager.preventSleepInAutoWatch ? Color.cyan : theme.secondaryText)
                        Text(L("自动监听防休眠", "Prevent Sleep in Auto-Watch"))
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(theme.primaryText)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                }
                .toggleStyle(.switch)
                .controlSize(.small)
                .fixedSize(horizontal: true, vertical: false)
                .help(L("开启自动模式期间阻止 Mac 因闲置休眠（显示器仍可正常熄灭）",
                        "Prevents idle sleep while Auto-Watch is running (display can still turn off)"))

                Spacer(minLength: 4)

                if !manager.sleepPreventionStatusText.isEmpty {
                    let isActiveHold = manager.isSleepAssertionActive
                    Text(manager.sleepPreventionStatusText)
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(isActiveHold ? (manager.isClamshellKeepAwakeActive ? Color.orange : Color.cyan) : theme.secondaryText)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(
                            Capsule()
                                .fill(isActiveHold ? (manager.isClamshellKeepAwakeActive ? Color.orange.opacity(0.12) : Color.cyan.opacity(0.12)) : theme.pillFill)
                        )
                } else {
                    Text(L("仅开启自动模式时生效", "Active only in Auto-Watch mode"))
                        .font(.system(size: 10.5))
                        .foregroundStyle(theme.secondaryText.opacity(0.75))
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                }
            }

            Divider()
                .opacity(0.2)

            if manager.preventSleepInAutoWatch {
                VStack(alignment: .leading, spacing: manager.isMacLaptop ? 10 : 14) {
                    HStack(spacing: 8) {
                        Text(L("生效模式", "Schedule"))
                            .font(.system(size: manager.isMacLaptop ? 12 : 13, weight: manager.isMacLaptop ? .medium : .semibold, design: .rounded))
                            .foregroundStyle(manager.isMacLaptop ? theme.secondaryText : theme.primaryText.opacity(0.9))

                        StudioSegmentedTrack {
                            ForEach(PortalSleepPreventMode.allCases) { mode in
                                StudioSegmentPill(
                                    title: mode.shortTitle,
                                    isSelected: manager.sleepPreventMode == mode,
                                    accentColor: .blue,
                                    size: manager.isMacLaptop ? .compact : .regular
                                ) {
                                    manager.setSleepPreventMode(mode)
                                }
                                .fixedSize(horizontal: true, vertical: false)
                            }
                        }

                        if manager.sleepPreventMode == .scheduled {
                            HStack(spacing: 4) {
                                Menu {
                                    ForEach(0..<24, id: \.self) { hour in
                                        Button(String(format: "%02d:00", hour)) {
                                            manager.setScheduleHours(start: hour, end: manager.scheduleEndHour)
                                        }
                                    }
                                } label: {
                                    Text(String(format: "%02d:00", manager.scheduleStartHour))
                                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                        .foregroundStyle(theme.primaryText)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 3.5)
                                        .background(
                                            RoundedRectangle(cornerRadius: 6)
                                                .fill(colorScheme == .dark ? Color.white.opacity(0.07) : Color.black.opacity(0.05))
                                        )
                                }
                                .menuStyle(.borderlessButton)
                                .fixedSize(horizontal: true, vertical: false)

                                Text("—")
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(theme.secondaryText)

                                Menu {
                                    ForEach(0..<24, id: \.self) { hour in
                                        Button(String(format: "%02d:00", hour)) {
                                            manager.setScheduleHours(start: manager.scheduleStartHour, end: hour)
                                        }
                                    }
                                } label: {
                                    Text(String(format: "%02d:00", manager.scheduleEndHour))
                                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                        .foregroundStyle(theme.primaryText)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 3.5)
                                        .background(
                                            RoundedRectangle(cornerRadius: 6)
                                                .fill(colorScheme == .dark ? Color.white.opacity(0.07) : Color.black.opacity(0.05))
                                        )
                                }
                                .menuStyle(.borderlessButton)
                                .fixedSize(horizontal: true, vertical: false)
                            }
                            .help(L("仅在该时间段内保持系统清醒（支持跨午夜，如 18:00 — 01:00）",
                                    "Keeps Mac awake only during this time window (overnight supported, e.g. 18:00 — 01:00)"))
                        } else if manager.sleepPreventMode == .idleTimeout {
                            Menu {
                                ForEach([1, 2, 4, 8], id: \.self) { hrs in
                                    Button(L("\(hrs) 小时无操作", "\(hrs)h idle")) {
                                        manager.setIdleTimeoutHours(hrs)
                                    }
                                }
                            } label: {
                                Text(L("\(manager.idleTimeoutHours) 小时无操作", "\(manager.idleTimeoutHours)h idle"))
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(theme.primaryText)
                                    .lineLimit(1)
                                    .fixedSize(horizontal: true, vertical: false)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3.5)
                                    .background(
                                        RoundedRectangle(cornerRadius: 6)
                                            .fill(colorScheme == .dark ? Color.white.opacity(0.07) : Color.black.opacity(0.05))
                                    )
                            }
                            .menuStyle(.borderlessButton)
                            .fixedSize(horizontal: true, vertical: false)
                            .help(L("连续指定小时未检测到键盘鼠标操作与 Portal 活动后自动放行休眠",
                                    "Allows sleep after the specified hours with no input or Portal activity"))
                        }

                        Spacer(minLength: 0)
                    }

                    if manager.isMacLaptop {
                        HStack(spacing: 8) {
                            Text(L("供电条件", "Power"))
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(theme.secondaryText)

                            StudioSegmentedTrack {
                                ForEach(PortalPowerCondition.allCases) { cond in
                                    StudioSegmentPill(
                                        title: cond.shortTitle,
                                        isSelected: manager.powerCondition == cond,
                                        accentColor: .blue,
                                        size: .compact
                                    ) {
                                        manager.setPowerCondition(cond)
                                    }
                                    .fixedSize(horizontal: true, vertical: false)
                                }
                            }

                            if manager.powerCondition == .always {
                                Menu {
                                    ForEach([15, 20, 30], id: \.self) { pct in
                                        Button(L("电量 ≤\(pct)% 停止", "Stop at ≤\(pct)%")) {
                                            manager.setLowBatteryThreshold(pct)
                                        }
                                    }
                                } label: {
                                    Text("≤\(manager.lowBatteryThreshold)%")
                                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                        .foregroundStyle(theme.primaryText)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 3.5)
                                        .background(
                                            RoundedRectangle(cornerRadius: 6)
                                                .fill(colorScheme == .dark ? Color.white.opacity(0.07) : Color.black.opacity(0.05))
                                        )
                                }
                                .menuStyle(.borderlessButton)
                                .fixedSize(horizontal: true, vertical: false)
                                .help(L("使用内置电池且电量低于阈值时自动释放防休眠断言",
                                        "Automatically releases sleep assertion when running on battery below threshold"))
                            }

                            Spacer(minLength: 0)

                            Toggle(isOn: Binding(
                                get: { manager.allowClamshellKeepAwake },
                                set: { manager.setAllowClamshellKeepAwake($0) }
                            )) {
                                Text(L("插电合盖防休眠", "Clamshell (AC)"))
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .foregroundStyle(manager.allowClamshellKeepAwake ? Color.orange : theme.secondaryText)
                                    .lineLimit(1)
                                    .fixedSize(horizontal: true, vertical: false)
                            }
                            .toggleStyle(.switch)
                            .controlSize(.mini)
                            .fixedSize(horizontal: true, vertical: false)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3.5)
                            .background(
                                Capsule()
                                    .fill(manager.allowClamshellKeepAwake ? Color.orange.opacity(0.13) : (colorScheme == .dark ? Color.white.opacity(0.05) : Color.black.opacity(0.03)))
                                    .overlay(Capsule().strokeBorder(manager.allowClamshellKeepAwake ? Color.orange.opacity(0.4) : theme.studioCardBorder, lineWidth: 0.8))
                            )
                            .help(L("接通电源且处于家庭局域网时阻止合盖休眠；拔电、离开家庭网络或退出应用后恢复正常",
                                    "Prevents lid-close sleep on AC power while on home LAN; restores on unplug, leaving LAN, or quit"))
                        }
                    }

                    Text(L("仅阻止系统因闲置休眠，显示器仍可按系统设置自动熄灭；离开局域网或退出自动模式后自动释放。",
                           "Prevents idle sleep only; the display can still sleep normally. Released when leaving LAN or stopping Auto-Watch."))
                        .font(.system(size: 11.5))
                        .foregroundStyle(theme.secondaryText.opacity(0.82))
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                Text(L("开启后，在自动增强监听期间阻止 Mac 因闲置进入睡眠（显示器仍可正常熄灭），避免 PS Portal 远程唤醒串流时中断。",
                       "Keeps your Mac from idle sleep while Auto-Watch is active (display can still turn off) so remote wake streams stay uninterrupted."))
                    .font(.system(size: 12))
                    .foregroundStyle(theme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func activeInterfaceSelector(
        activeInterfaces: [ActiveInterfaceInfo],
        selectedInterface: String,
        selectedInfo: ActiveInterfaceInfo?,
        disabled: Bool,
        width: CGFloat? = nil,
        expandWidth: Bool = false,
        useCardStyle: Bool = false,
        controlHeight: CGFloat? = nil,
        fontSize: CGFloat? = nil,
        horizontalPadding: CGFloat? = nil,
        verticalPadding: CGFloat? = nil,
        dotSize: CGFloat = 6,
        controlCornerRadius: CGFloat? = nil,
        onSelect: @escaping (String) -> Void,
        onRefresh: @escaping () -> Void
    ) -> some View {
        let hasIP = !(selectedInfo?.ip ?? "").isEmpty
        let labelText = expandWidth
            ? (selectedInfo?.displayName ?? selectedInterface)
            : (selectedInfo?.compactDisplayName ?? selectedInterface)
        let cornerRadius: CGFloat = controlCornerRadius ?? (useCardStyle ? 8 : 6)
        let resolvedFontSize: CGFloat = fontSize ?? (useCardStyle ? 11 : 11.5)
        let resolvedHorizontalPadding: CGFloat = horizontalPadding ?? (useCardStyle ? 10 : 8)
        let resolvedVerticalPadding: CGFloat = verticalPadding ?? (useCardStyle ? 6 : 5.5)
        let fillColor: Color = useCardStyle
            ? theme.studioCardFill
            : (colorScheme == .dark ? Color.white.opacity(0.06) : Color.black.opacity(0.04))

        return Menu {
            ForEach(activeInterfaces) { iface in
                Button {
                    onSelect(iface.name)
                } label: {
                    if selectedInterface == iface.name {
                        Label(iface.displayName, systemImage: "checkmark")
                    } else {
                        Text(iface.displayName)
                    }
                }
            }
            Divider()
            Button {
                onRefresh()
            } label: {
                Label(L("重新检测活跃网卡", "Redetect Active Interfaces"), systemImage: "arrow.clockwise")
            }
        } label: {
            HStack(spacing: 6) {
                Circle()
                    .fill(hasIP ? Color.green : Color.orange)
                    .frame(width: dotSize, height: dotSize)
                Text(labelText)
                    .font(.system(size: resolvedFontSize, weight: .medium, design: .monospaced))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                if width != nil || expandWidth {
                    Spacer(minLength: 4)
                }
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: fontSize != nil ? 10 : 9))
                    .foregroundStyle(theme.secondaryText)
            }
            .foregroundStyle(theme.primaryText)
            .padding(.horizontal, resolvedHorizontalPadding)
            .padding(.vertical, resolvedVerticalPadding)
            .frame(width: expandWidth ? nil : width)
            .frame(maxWidth: expandWidth ? .infinity : nil)
            .frame(minHeight: controlHeight)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(fillColor)
                    .overlay(RoundedRectangle(cornerRadius: cornerRadius).strokeBorder(theme.studioCardBorder, lineWidth: 0.8))
            )
        }
        .buttonStyle(.plain)
        .pointingHandOnHover()
        .disabled(disabled)
    }

    // MARK: - 状态指示徽章

    private var statusBadgeColor: Color {
        switch manager.engineState {
        case .disabled:
            return .gray
        case .idle:
            return .blue
        case .authorizing, .starting, .autoBursting, .manualListening, .stopping:
            return .orange
        case .autoWatching:
            return .cyan
        case .enhancingActive:
            return .green
        case .suspendedOutOfLAN, .needsConfiguration, .deviceOffline, .alreadyStreamingHint:
            return .yellow
        case .error:
            return .red
        }
    }

    private var statusBadgeView: some View {
        let tint = statusBadgeColor
        return HStack(spacing: 6) {
            Circle()
                .fill(tint)
                .frame(width: 7, height: 7)

            Text(manager.engineState.badgeText(
                listenRemaining: manager.listenRemainingSeconds,
                cooldownRemaining: manager.cooldownRemainingSeconds
            ))
            .font(.system(size: 11, weight: .bold, design: .monospaced))
            .monospacedDigit()
            .foregroundStyle(tint)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(
            Capsule()
                .fill(tint.opacity(0.13))
        )
    }

    // MARK: - 实时日志控制台

    private var liveLogCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "terminal.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(Color.green)
                    Text(L("运行日志与连接状态", "Runtime Logs & Status"))
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(theme.primaryText)

                    if manager.engineState != .disabled {
                        statusBadgeView
                    }
                }

                Spacer()

                HStack(spacing: 10) {
                    Button {
                        manager.openDebugLogFile()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "doc.text.magnifyingglass")
                                .font(.system(size: 11))
                            Text(L("定位日志", "Reveal Log"))
                                .font(.system(size: 11))
                        }
                        .foregroundStyle(manager.debugModeEnabled ? Color.orange : theme.secondaryText)
                    }
                    .buttonStyle(.plain)
                    .pointingHandOnHover()
                    .help(L("在访达中定位 ~/Library/Logs/Portal-High-Bitrate/psportal.log",
                            "Reveal ~/Library/Logs/Portal-High-Bitrate/psportal.log in Finder"))

                    Button {
                        manager.copyLogs()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "doc.on.doc")
                                .font(.system(size: 11))
                            Text(L("复制", "Copy"))
                                .font(.system(size: 11))
                        }
                        .foregroundStyle(theme.secondaryText)
                    }
                    .buttonStyle(.plain)
                    .pointingHandOnHover()
                    .help(L("复制运行日志", "Copy runtime logs"))

                    Button {
                        manager.clearLogs()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "trash")
                                .font(.system(size: 11))
                            Text(L("清空", "Clear"))
                                .font(.system(size: 11))
                        }
                        .foregroundStyle(theme.secondaryText)
                    }
                    .buttonStyle(.plain)
                    .pointingHandOnHover()
                }
            }

            portalLogConsole
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.black.opacity(colorScheme == .dark ? 0.45 : 0.85))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(theme.studioCardBorder, lineWidth: 0.8))
                )
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(theme.studioCardFill)
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(theme.studioCardBorder, lineWidth: 0.8))
        )
    }

    private var portalLogConsole: some View {
        ScrollViewReader { proxy in
            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: 0) {
                    VStack(alignment: .leading, spacing: 4) {
                        if manager.logs.isEmpty {
                            Text(L("暂无日志，启动增强或开启自动模式后显示运行记录",
                                   "No logs yet. Start Booster or enable Auto-Watch to see activity."))
                                .font(.system(size: 12, design: .monospaced))
                                .foregroundStyle(Color.white.opacity(0.55))
                                .padding(.vertical, 8)
                        } else {
                            ForEach(manager.logs) { entry in
                                let displayLine = portalLogDisplayLine(for: entry)
                                Text(displayLine)
                                    .font(.system(size: 12, design: .monospaced))
                                    .monospacedDigit()
                                    .foregroundStyle(logColor(for: displayLine))
                                    .textSelection(.enabled)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .id(entry.id)
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    .padding([.horizontal, .top], 10)
                    .padding(.bottom, 9)
                    .frame(maxWidth: .infinity, alignment: .topLeading)

                    Color.clear
                        .frame(height: 1)
                        .id("portal_log_bottom")
                }
                .background(
                    GeometryReader { geo in
                        Color.clear.preference(key: LogContentHeightPreferenceKey.self, value: geo.size.height)
                    }
                )
                .onPreferenceChange(LogContentHeightPreferenceKey.self) { _ in
                    guard !manager.logs.isEmpty,
                          Date().timeIntervalSince(manager.lastLogAppendAt) < 0.6 else { return }
                    proxy.scrollTo("portal_log_bottom", anchor: .bottom)
                }
            }
            .onAppear {
                guard !manager.logs.isEmpty else { return }
                DispatchQueue.main.async {
                    proxy.scrollTo("portal_log_bottom", anchor: .bottom)
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                    proxy.scrollTo("portal_log_bottom", anchor: .bottom)
                }
            }
            .onChange(of: manager.logs.last?.id) { lastId in
                guard lastId != nil else { return }
                DispatchQueue.main.async {
                    proxy.scrollTo("portal_log_bottom", anchor: .bottom)
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
                    proxy.scrollTo("portal_log_bottom", anchor: .bottom)
                }
            }
        }
    }

    private func portalLogDisplayLine(for entry: PortalLogEntry) -> String {
        guard entry.id == manager.activeTimerLogID,
              let kind = manager.activeTimerLogKind else {
            return entry.text
        }
        let body: String
        switch kind {
        case "preflight":
            if let rem = manager.preflightRemainingSeconds, rem > 0 {
                body = L("[连接] 正在确认 PS5 在线状态（剩余 \(rem)s）", "[Connect] Checking PS5 reachability (\(rem)s left)")
            } else {
                body = L("[连接] 正在确认 PS5 在线状态", "[Connect] Checking PS5 reachability")
            }
        case "handshake":
            if manager.isListening, let rem = manager.listenRemainingSeconds, rem > 0 {
                body = L("[握手] 正在协商码率，请在 Portal 点击连接（剩余 \(rem)s）", "[Handshake] Waiting for Portal connection (\(rem)s left)")
            } else {
                body = L("[握手] 正在协商码率，请在 Portal 点击连接", "[Handshake] Waiting for Portal connection")
            }
        case "already_streaming":
            if let rem = manager.cooldownRemainingSeconds, rem > 0 {
                body = L("[提示] 检测到已有串流，断开重连后生效（剩余 \(rem)s）", "[Hint] Stream already active; reconnect to apply (\(rem)s left)")
            } else {
                body = L("[提示] 检测到已有串流，断开重连后生效", "[Hint] Stream already active; reconnect to apply")
            }
        case "timeout":
            let total = max(1, manager.activeTimerLogTotal)
            if let rem = manager.cooldownRemainingSeconds, rem > 0 {
                body = L("[提示] 连接超时未完成协商（\(total)s 后恢复待命，剩余 \(rem)s）", "[Hint] Handshake timed out (cooldown \(total)s, \(rem)s left)")
            } else {
                body = L("[提示] 连接超时未完成协商", "[Hint] Handshake timed out")
            }
        default:
            return entry.text
        }
        if manager.debugModeEnabled, entry.text.hasPrefix("["), let closeIdx = entry.text.firstIndex(of: "]") {
            let prefix = String(entry.text[...closeIdx])
            if prefix.contains(":") {
                return "\(prefix) \(body)"
            }
        }
        return body
    }

    private func logColor(for line: String) -> Color {
        if line.contains("[DEBUG") {
            return Color.orange.opacity(0.92)
        }
        if line.contains("[生效]") || line.contains("[成功]") || line.contains("[就绪]") ||
            line.contains("[Active]") || line.contains("[Success]") || line.contains("[Ready]") ||
            line.contains("[ACCEPTED]") || line.contains("[ACTIVE]") || line.contains("[SUCCESS]") ||
            line.contains("🎉") || line.contains("✅") {
            return Color.green
        }
        if line.contains("[握手]") || line.contains("[连接]") || line.contains("[启动]") ||
            line.contains("[设备]") || line.contains("[注入]") || line.contains("[响应]") ||
            line.contains("[路由]") || line.contains("[识别]") || line.contains("[自愈]") ||
            line.contains("[Handshake]") || line.contains("[Connect]") || line.contains("[Start]") ||
            line.contains("[Device]") || line.contains("[Inject]") || line.contains("[Reply]") ||
            line.contains("[Route]") || line.contains("[Match]") || line.contains("[Recover]") ||
            line.contains("[PATCH]") || line.contains("[FORWARD]") || line.contains("🚀") || line.contains("🎯") {
            return Color.cyan
        }
        if line.contains("[提示]") || line.contains("[警告]") || line.contains("[准备]") ||
            line.contains("[指引]") || line.contains("[诊断]") ||
            line.contains("[Hint]") || line.contains("[Warn]") || line.contains("[Prep]") ||
            line.contains("[Guide]") || line.contains("[Diag]") ||
            line.contains("[WARNING]") || line.contains("[WAITING]") || line.contains("⚡️") || line.contains("⚠️") {
            return Color.yellow
        }
        if line.contains("[错误]") || line.contains("[失败]") ||
            line.contains("[Error]") || line.contains("[Failed]") ||
            line.contains("[ERROR]") || line.contains("❌") || line.contains("Traceback") || line.contains("Error") {
            return Color.red
        }
        return Color.white.opacity(0.92)
    }
}
