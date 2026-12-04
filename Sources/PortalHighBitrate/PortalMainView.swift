import SwiftUI
import AppKit

public enum AppTab: String, CaseIterable, Identifiable {
    case booster = "串流增强"
    case about = "关于应用"

    public var id: String { rawValue }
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
    @ObservedObject var navState: AppNavigationState
    @Environment(\.colorScheme) private var colorScheme

    private var theme: LiquidGlassTheme {
        LiquidGlassTheme(colorScheme: colorScheme)
    }

    public init(navState: AppNavigationState = .shared) {
        self.navState = navState
    }

    public var body: some View {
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
                        if navState.selectedTab == .about {
                            AboutPortalView(theme: theme)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                        } else {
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
                if manager.discoveredDevices.isEmpty && !manager.isScanningDevices {
                    manager.scanLocalDevices()
                }
            }
        }
    }

    // MARK: - 顶部导航栏（对齐 SysPulse MainStudioWindowView）

    private var topNavigationBar: some View {
        let tabs = AppTab.allCases
        let tabWidth: CGFloat = 92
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

                                Text(tab.rawValue)
                                    .font(.system(size: 14, weight: isSelected ? .bold : .medium, design: .rounded))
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

            HStack(spacing: 0) {
                Spacer()

                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        updater.checkForUpdates(userInitiated: true)
                    }
                } label: {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(updater.hasUpdateAvailable ? Color.cyan : Color.green)
                            .frame(width: 6, height: 6)
                        Text(updater.hasUpdateAvailable ? "\(AppEnvironmentInfo.versionDisplay) · 有更新" : AppEnvironmentInfo.versionDisplay)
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
                .help("点击检查 GitHub 最新版本更新")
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

    private var appIconDropdownMenu: some View {
        VStack(alignment: .leading, spacing: 3) {
            iconMenuRow(icon: "arrow.triangle.2.circlepath", title: "检查更新") {
                navState.isIconMenuPresented = false
                updater.checkForUpdates(userInitiated: true)
            }
            iconMenuRow(icon: "folder.fill", title: "打开模块目录") {
                navState.isIconMenuPresented = false
                manager.openPluginFolder()
            }
            iconMenuRow(icon: "arrow.clockwise", title: "重载配置") {
                navState.isIconMenuPresented = false
                manager.reloadPlugin()
            }

            Divider()
                .padding(.vertical, 2)

            iconMenuRow(icon: "info.circle", title: "关于应用") {
                navState.isIconMenuPresented = false
                withAnimation(.spring(response: 0.34, dampingFraction: 0.74)) {
                    navState.isUpdateModalPresented = false
                    navState.selectedTab = .about
                }
            }
            iconMenuRow(icon: "power", title: "退出应用") {
                navState.isIconMenuPresented = false
                NSApplication.shared.terminate(nil)
            }
        }
        .padding(6)
        .frame(width: 176)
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
            pluginActionToolbar
                .frame(width: contentW)

            VStack(spacing: 14) {
                mainControlCard
                    .frame(width: contentW)

                liveLogCard
                    .frame(width: contentW)
                    .frame(maxHeight: .infinity)
            }
        }
    }

    private var pluginActionToolbar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 6) {
                Circle()
                    .fill(statusBadgeColor)
                    .frame(width: 7, height: 7)
                if let updateMsg = manager.updateStatusMessage, !updateMsg.isEmpty {
                    Text(updateMsg)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(theme.secondaryText)
                } else {
                    Text("协议基线 [\(manager.installedCommitSHA)] · \(manager.installedCommitDate)")
                        .font(.system(size: 11.5, design: .monospaced))
                        .foregroundStyle(theme.secondaryText)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(theme.studioCardFill)
                    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(theme.studioCardBorder, lineWidth: 0.8))
            )

            Spacer()

            HStack(spacing: 8) {
                Button {
                    manager.checkForPluginUpdates()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: manager.isCheckingForUpdates ? "arrow.triangle.2.circlepath" : "arrow.down.circle")
                            .font(.system(size: 12))
                        Text(manager.isCheckingForUpdates ? "检查中…" : "检查上游更新")
                            .font(.system(size: 12, weight: .medium))
                    }
                    .foregroundStyle(theme.primaryText)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(theme.studioCardFill)
                            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(theme.studioCardBorder, lineWidth: 0.8))
                    )
                }
                .buttonStyle(.plain)
                .pointingHandOnHover()
                .disabled(manager.isCheckingForUpdates)
                .help("检查 atameric/ps5-portal-high-bitrate 远端最新提交")

                Button {
                    manager.openPluginFolder()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "folder.fill")
                            .font(.system(size: 12))
                        Text("打开模块目录")
                            .font(.system(size: 12, weight: .medium))
                    }
                    .foregroundStyle(theme.primaryText)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(theme.studioCardFill)
                            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(theme.studioCardBorder, lineWidth: 0.8))
                    )
                }
                .buttonStyle(.plain)
                .pointingHandOnHover()
                .help("打开 ~/Library/Application Support/Portal-High-Bitrate")

                Button {
                    manager.reloadPlugin()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 12))
                        Text("重载配置")
                            .font(.system(size: 12, weight: .medium))
                    }
                    .foregroundStyle(theme.primaryText)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(theme.studioCardFill)
                            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(theme.studioCardBorder, lineWidth: 0.8))
                    )
                }
                .buttonStyle(.plain)
                .pointingHandOnHover()
                .help("重新读取 manifest.json 与 config.json")
            }
        }
    }

    // MARK: - 主控制卡片

    private var mainControlCard: some View {
        VStack(spacing: 16) {
            HStack(alignment: .center, spacing: 16) {
                PortalAppIconView(size: 58, forcedColorScheme: colorScheme)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text("PS Portal 串流画质增强")
                            .font(.system(size: 18, weight: .bold, design: .rounded))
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
                    }

                    HStack(spacing: 6) {
                        Text("上游项目:")
                            .font(.system(size: 12))
                            .foregroundStyle(theme.secondaryText)
                            .fixedSize(horizontal: true, vertical: false)

                        Button {
                            if let url = URL(string: manager.pluginRepo) {
                                NSWorkspace.shared.open(url)
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Text("atameric/ps5-portal-high-bitrate")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(Color.cyan)
                                    .lineLimit(1)
                                Image(systemName: "arrow.up.right.square")
                                    .font(.system(size: 10))
                                    .foregroundStyle(Color.cyan)
                            }
                        }
                        .buttonStyle(.plain)
                        .pointingHandOnHover()
                    }

                    HStack(spacing: 6) {
                        Image(systemName: manager.isStreamActive ? "sparkles" : (manager.autoWatchEnabled ? "eye.fill" : "checkmark.shield.fill"))
                            .font(.system(size: 11))
                            .foregroundStyle(manager.isStreamActive ? Color.green : Color.blue)
                        Text(manager.engineState.subtitle(bitrateTag: manager.targetBitrate.shortTag))
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(theme.primaryText.opacity(0.9))
                            .lineLimit(2)
                    }
                    .padding(.top, 2)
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
                    .help("开启后记录 ARP、分片重组与 UDP/9296 握手日志，并写入 ~/Library/Logs/Portal-High-Bitrate/psportal.log")

                    Toggle(isOn: Binding(
                        get: { manager.autoWatchEnabled },
                        set: { manager.setAutoWatchEnabled($0) }
                    )) {
                        HStack(spacing: 5) {
                            Image(systemName: "bolt.badge.automatic")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(manager.autoWatchEnabled ? Color.blue : theme.secondaryText)
                            Text("自动增强")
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
                    .help("开启后后台通过只读 BPF 监听连接活动，Portal 连接 PS5 时自动改写码率")

                    if case .enhancingActive = manager.engineState {
                        Button {
                            manager.endEnhancementSession(reason: "用户手动结束当前会话状态")
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "checkmark.circle")
                                    .font(.system(size: 11.5))
                                Text("结束会话")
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
                            Text("恢复直连")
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
                    .help("异常退出后若设备无法通信，点此清理 ARP 缓存并恢复直连")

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
                            Text(manager.isStopping ? "停止中..." : (manager.isRunning ? (manager.autoWatchEnabled ? "停止监听" : "停止增强") : "启动画质增强"))
                                .font(.system(size: 14, weight: .bold))
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                        }
                        .padding(.horizontal, 20)
                        .padding(.vertical, 10)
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

            Divider()
                .opacity(0.2)

            // 码率档位与网络参数配置表单
            HStack(alignment: .top, spacing: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Text("目标码率")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(theme.primaryText)
                        Text("所选为码率上限，实际码率随画面动态调节")
                            .font(.system(size: 11))
                            .foregroundStyle(theme.secondaryText.opacity(0.85))
                            .lineLimit(1)
                    }

                    HStack(spacing: 8) {
                        ForEach(BitrateProfile.allCases) { profile in
                            let isSelected = manager.targetBitrate == profile
                            Button {
                                manager.setTargetBitrate(profile)
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack {
                                        Text(profile.rawValue)
                                            .font(.system(size: 13, weight: isSelected ? .bold : .medium))
                                            .foregroundStyle(isSelected ? Color.white : theme.primaryText)
                                        Spacer()
                                        if isSelected {
                                            Image(systemName: "checkmark.circle.fill")
                                                .font(.system(size: 12))
                                                .foregroundStyle(Color.white)
                                        }
                                    }
                                    Text(profile.description)
                                        .font(.system(size: 10))
                                        .foregroundStyle(isSelected ? Color.white.opacity(0.85) : theme.secondaryText)
                                        .lineLimit(2)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .frame(maxWidth: .infinity, minHeight: 58, alignment: .leading)
                                .background(
                                    RoundedRectangle(cornerRadius: 10)
                                        .fill(
                                            isSelected
                                                ? Color.blue.opacity(0.85)
                                                : (colorScheme == .dark ? Color.white.opacity(0.06) : Color.black.opacity(0.04))
                                        )
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 10)
                                                .strokeBorder(
                                                    isSelected ? Color.blue : theme.studioCardBorder,
                                                    lineWidth: 0.8
                                                )
                                        )
                                )
                            }
                            .buttonStyle(.plain)
                            .pointingHandOnHover()
                            .disabled(manager.isStopping || (manager.isRunning && manager.engineState != .autoWatching))
                        }
                    }

                    HStack(spacing: 8) {
                        Text("运行模式:")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(theme.secondaryText)

                        HStack(spacing: 4) {
                            ForEach(PortalRelayMode.allCases) { mode in
                                let isModeActive = manager.relayMode == mode
                                Button {
                                    manager.relayMode = mode
                                    manager.saveConfig()
                                } label: {
                                    Text(mode.title)
                                        .font(.system(size: 11, weight: isModeActive ? .semibold : .medium))
                                        .foregroundStyle(isModeActive ? Color.white : theme.secondaryText)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 4)
                                        .background(
                                            Capsule()
                                                .fill(isModeActive ? Color.blue.opacity(0.85) : Color.clear)
                                        )
                                }
                                .buttonStyle(.plain)
                                .pointingHandOnHover()
                                .help(mode.subtitle)
                            }
                        }
                        .padding(3)
                        .background(
                            Capsule()
                                .fill(colorScheme == .dark ? Color.white.opacity(0.06) : Color.black.opacity(0.04))
                                .overlay(Capsule().strokeBorder(theme.studioCardBorder, lineWidth: 0.8))
                        )
                        .disabled(manager.isRunning)

                        Text(manager.relayMode.subtitle)
                            .font(.system(size: 10.5))
                            .foregroundStyle(theme.secondaryText.opacity(0.85))
                            .lineLimit(1)
                    }
                    .padding(.top, 2)
                }
                .frame(maxWidth: .infinity)

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("网络参数与设备 IP")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(theme.primaryText)

                        Spacer()

                        Button {
                            manager.scanLocalDevices()
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: manager.isScanningDevices ? "arrow.triangle.2.circlepath" : "antenna.radiowaves.left.and.right")
                                    .font(.system(size: 11))
                                Text(manager.isScanningDevices ? "扫描中..." : "扫描局域网设备")
                                    .font(.system(size: 11, weight: .medium))
                            }
                            .foregroundStyle(Color.blue)
                        }
                        .buttonStyle(.plain)
                        .pointingHandOnHover()
                        .disabled(manager.isScanningDevices)
                    }

                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("网卡接口")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(theme.secondaryText)

                            activeInterfaceSelector(
                                activeInterfaces: manager.activeInterfaces,
                                selectedInterface: manager.selectedInterface,
                                selectedInfo: manager.selectedInterfaceInfo,
                                disabled: manager.isStopping || (manager.isRunning && manager.engineState != .autoWatching),
                                width: 190,
                                controlHeight: 38,
                                fontSize: 13,
                                horizontalPadding: 10,
                                verticalPadding: 8.5,
                                dotSize: 7,
                                controlCornerRadius: 8,
                                onSelect: { manager.selectInterface($0) },
                                onRefresh: { manager.detectInterfaces() }
                            )
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 4) {
                                Image(systemName: "tv.fill")
                                    .font(.system(size: 11))
                                Text("PS5 IP (必填)")
                                    .font(.system(size: 12, weight: .semibold))
                            }
                            .foregroundStyle(Color.blue)

                            TextField("例如 192.168.1.50", text: $manager.ps5IP)
                                .textFieldStyle(.plain)
                                .font(.system(size: 13, weight: .medium, design: .monospaced))
                                .foregroundStyle(Color.blue)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8.5)
                                .frame(minHeight: 38)
                                .background(
                                    RoundedRectangle(cornerRadius: 8)
                                        .fill(Color.blue.opacity(colorScheme == .dark ? 0.12 : 0.08))
                                        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.blue.opacity(0.35), lineWidth: 0.8))
                                )
                                .disabled(manager.isRunning)
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 4) {
                                Image(systemName: "gamecontroller.fill")
                                    .font(.system(size: 11))
                                Text("PS Portal IP (必填)")
                                    .font(.system(size: 12, weight: .semibold))
                            }
                            .foregroundStyle(Color.indigo)

                            TextField("例如 192.168.1.107", text: $manager.portalIP)
                                .textFieldStyle(.plain)
                                .font(.system(size: 13, weight: .medium, design: .monospaced))
                                .foregroundStyle(Color.indigo)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8.5)
                                .frame(minHeight: 38)
                                .background(
                                    RoundedRectangle(cornerRadius: 8)
                                        .fill(Color.indigo.opacity(colorScheme == .dark ? 0.12 : 0.08))
                                        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.indigo.opacity(0.35), lineWidth: 0.8))
                                )
                                .disabled(manager.isRunning)
                        }
                    }

                    let sonyOnly = manager.discoveredDevices.filter(\.isLikelySony)
                    let hasPortalCandidate = sonyOnly.contains(where: { $0.role == .portalClient })
                    let displayedDevices = hasPortalCandidate ? sonyOnly : manager.discoveredDevices
                    HStack(spacing: 8) {
                        if !displayedDevices.isEmpty {
                            Text(hasPortalCandidate ? "检测到 Sony 设备:" : "扫描结果:")
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(theme.secondaryText)

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 6) {
                                    ForEach(displayedDevices) { dev in
                                        Menu {
                                            Button("设为 PS5 IP (\(dev.ip))") {
                                                manager.bindDiscoveredDevice(dev, as: .ps5Host)
                                            }
                                            Button("设为 PS Portal IP (\(dev.ip))") {
                                                manager.bindDiscoveredDevice(dev, as: .portalClient)
                                            }
                                            if let iface = dev.interfaceName, iface != manager.selectedInterface {
                                                Button("切换至所在网卡 (\(iface))") {
                                                    manager.selectInterface(iface)
                                                }
                                            }
                                        } label: {
                                            let isPS5Role = dev.role == .ps5Host
                                            let isPortalRole = dev.role == .portalClient
                                            let roleTag = isPS5Role ? "PS5" : (isPortalRole ? "Portal" : (dev.isLikelySony ? "Sony" : "终端"))
                                            let iconName = isPS5Role ? "tv.fill" : (isPortalRole ? "gamecontroller.fill" : "desktopcomputer")
                                            let tintColor: Color = isPS5Role ? .blue : (isPortalRole ? .indigo : theme.secondaryText)
                                            let crossIface = dev.interfaceName != nil && dev.interfaceName != manager.selectedInterface
                                            HStack(spacing: 4.5) {
                                                Image(systemName: iconName)
                                                    .font(.system(size: 10.5))
                                                Text("\(roleTag) · \(dev.ip)")
                                                    .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                                                if crossIface, let iface = dev.interfaceName {
                                                    Text("(\(iface))")
                                                        .font(.system(size: 10, design: .monospaced))
                                                        .foregroundStyle(Color.orange)
                                                }
                                            }
                                            .foregroundStyle(tintColor)
                                            .padding(.horizontal, 9)
                                            .padding(.vertical, 4)
                                            .background(
                                                Capsule()
                                                    .fill(tintColor.opacity(0.12))
                                                    .overlay(Capsule().strokeBorder(tintColor.opacity(0.3), lineWidth: 0.8))
                                            )
                                        }
                                        .buttonStyle(.plain)
                                        .pointingHandOnHover()
                                        .disabled(manager.isStopping || (manager.isRunning && manager.engineState != .autoWatching))
                                        .help(dev.matchReasons.isEmpty ? dev.label : "\(dev.label) · 依据: \(dev.matchReasons.joined(separator: ", "))")
                                    }
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        } else {
                            HStack(spacing: 6) {
                                Image(systemName: "info.circle")
                                    .font(.system(size: 11))
                                Text("点击右上角「扫描局域网设备」自动识别 PS5 / Portal IP")
                                    .font(.system(size: 11.5))
                            }
                            .foregroundStyle(theme.secondaryText.opacity(0.75))
                        }
                    }
                    .frame(minHeight: 28, alignment: .leading)
                    .padding(.top, 2)
                }
                .frame(width: 530)
            }

            Divider()
                .opacity(0.16)

            portalSleepPreventionBar
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(theme.studioCardFill)
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(theme.studioCardBorder, lineWidth: 0.8))
        )
    }

    private var portalSleepPreventionBar: some View {
        HStack(spacing: 10) {
            Toggle(isOn: Binding(
                get: { manager.preventSleepInAutoWatch },
                set: { manager.setPreventSleepInAutoWatch($0) }
            )) {
                HStack(spacing: 5) {
                    Image(systemName: "cup.and.saucer.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(manager.preventSleepInAutoWatch ? Color.cyan : theme.secondaryText)
                    Text("防休眠")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(theme.primaryText)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                }
            }
            .toggleStyle(.switch)
            .controlSize(.small)
            .fixedSize(horizontal: true, vertical: false)
            .help("开启自动模式期间阻止 Mac 因闲置休眠（显示器仍可正常熄灭）")

            if manager.preventSleepInAutoWatch {
                HStack(spacing: 3) {
                    ForEach(PortalSleepPreventMode.allCases) { mode in
                        let isActive = manager.sleepPreventMode == mode
                        Button {
                            manager.setSleepPreventMode(mode)
                        } label: {
                            Text(mode.shortTitle)
                                .font(.system(size: 10.5, weight: isActive ? .semibold : .medium))
                                .foregroundStyle(isActive ? Color.white : theme.secondaryText)
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3.5)
                                .background(Capsule().fill(isActive ? Color.cyan.opacity(0.85) : Color.clear))
                        }
                        .buttonStyle(.plain)
                        .pointingHandOnHover()
                    }
                }
                .padding(2.5)
                .background(
                    Capsule()
                        .fill(colorScheme == .dark ? Color.white.opacity(0.06) : Color.black.opacity(0.04))
                        .overlay(Capsule().strokeBorder(theme.studioCardBorder, lineWidth: 0.8))
                )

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
                    .help("仅在该时间段内保持系统清醒（支持跨午夜，如 18:00 — 01:00）")
                } else if manager.sleepPreventMode == .idleTimeout {
                    Menu {
                        ForEach([1, 2, 4, 8], id: \.self) { hrs in
                            Button("\(hrs) 小时无操作") {
                                manager.setIdleTimeoutHours(hrs)
                            }
                        }
                    } label: {
                        Text("\(manager.idleTimeoutHours) 小时无操作")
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
                    .help("连续指定小时未检测到键盘鼠标操作与 Portal 活动后自动放行休眠")
                }

                if manager.isMacLaptop {
                    HStack(spacing: 3) {
                        ForEach(PortalPowerCondition.allCases) { cond in
                            let isCondActive = manager.powerCondition == cond
                            Button {
                                manager.setPowerCondition(cond)
                            } label: {
                                Text(cond.shortTitle)
                                    .font(.system(size: 10.5, weight: isCondActive ? .semibold : .medium))
                                    .foregroundStyle(isCondActive ? Color.white : theme.secondaryText)
                                    .lineLimit(1)
                                    .fixedSize(horizontal: true, vertical: false)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 3.5)
                                    .background(Capsule().fill(isCondActive ? Color.blue.opacity(0.85) : Color.clear))
                            }
                            .buttonStyle(.plain)
                            .pointingHandOnHover()
                        }
                    }
                    .padding(2.5)
                    .background(
                        Capsule()
                            .fill(colorScheme == .dark ? Color.white.opacity(0.06) : Color.black.opacity(0.04))
                            .overlay(Capsule().strokeBorder(theme.studioCardBorder, lineWidth: 0.8))
                    )

                    if manager.powerCondition == .always {
                        Menu {
                            ForEach([15, 20, 30], id: \.self) { pct in
                                Button("电量 ≤\(pct)% 停止") {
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
                        .help("使用内置电池且电量低于阈值时自动释放防休眠断言")
                    }

                    Toggle(isOn: Binding(
                        get: { manager.allowClamshellKeepAwake },
                        set: { manager.setAllowClamshellKeepAwake($0) }
                    )) {
                        Text("插电合盖防休眠")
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
                    .help("接通电源且处于家庭局域网时阻止合盖休眠；拔电、离开家庭网络或退出应用后恢复正常")
                }
            }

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
                Text("仅开启自动模式时生效")
                    .font(.system(size: 10.5))
                    .foregroundStyle(theme.secondaryText.opacity(0.75))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
        }
    }

    private func activeInterfaceSelector(
        activeInterfaces: [ActiveInterfaceInfo],
        selectedInterface: String,
        selectedInfo: ActiveInterfaceInfo?,
        disabled: Bool,
        width: CGFloat? = nil,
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
        let labelText = selectedInfo?.compactDisplayName ?? selectedInterface
        let cornerRadius: CGFloat = controlCornerRadius ?? 6
        let resolvedFontSize: CGFloat = fontSize ?? 11.5
        let resolvedHorizontalPadding: CGFloat = horizontalPadding ?? 8
        let resolvedVerticalPadding: CGFloat = verticalPadding ?? 5.5
        let fillColor: Color = colorScheme == .dark ? Color.white.opacity(0.06) : Color.black.opacity(0.04)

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
                Label("重新检测活跃网卡", systemImage: "arrow.clockwise")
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
                if width != nil {
                    Spacer(minLength: 2)
                }
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: fontSize != nil ? 10 : 9))
                    .foregroundStyle(theme.secondaryText)
            }
            .foregroundStyle(theme.primaryText)
            .padding(.horizontal, resolvedHorizontalPadding)
            .padding(.vertical, resolvedVerticalPadding)
            .frame(width: width)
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
                    Text("运行日志与连接状态")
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
                            Text("定位日志文件")
                                .font(.system(size: 11))
                        }
                        .foregroundStyle(manager.debugModeEnabled ? Color.orange : theme.secondaryText)
                    }
                    .buttonStyle(.plain)
                    .pointingHandOnHover()
                    .help("在访达中定位 ~/Library/Logs/Portal-High-Bitrate/psportal.log")

                    Button {
                        manager.copyLogs()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "doc.on.doc")
                                .font(.system(size: 11))
                            Text("复制日志")
                                .font(.system(size: 11))
                        }
                        .foregroundStyle(theme.secondaryText)
                    }
                    .buttonStyle(.plain)
                    .pointingHandOnHover()

                    Button {
                        manager.clearLogs()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "trash")
                                .font(.system(size: 11))
                            Text("清空")
                                .font(.system(size: 11))
                        }
                        .foregroundStyle(theme.secondaryText)
                    }
                    .buttonStyle(.plain)
                    .pointingHandOnHover()
                }
            }

            portalLogConsole
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .fill(Color.black.opacity(colorScheme == .dark ? 0.45 : 0.85))
                        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(theme.studioCardBorder, lineWidth: 0.8))
                )
        }
        .padding(16)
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
                            Text("暂无日志，启动增强或开启自动模式后显示运行记录")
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
                    .frame(maxWidth: .infinity, minHeight: 179, alignment: .topLeading)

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
                body = "[连接] 正在确认 PS5 在线状态（剩余 \(rem)s）"
            } else {
                body = "[连接] 正在确认 PS5 在线状态"
            }
        case "handshake":
            if manager.isListening, let rem = manager.listenRemainingSeconds, rem > 0 {
                body = "[握手] 正在协商码率，请在 Portal 点击连接（剩余 \(rem)s）"
            } else {
                body = "[握手] 正在协商码率，请在 Portal 点击连接"
            }
        case "already_streaming":
            if let rem = manager.cooldownRemainingSeconds, rem > 0 {
                body = "[提示] 检测到已有串流，断开重连后生效（剩余 \(rem)s）"
            } else {
                body = "[提示] 检测到已有串流，断开重连后生效"
            }
        case "timeout":
            let total = max(1, manager.activeTimerLogTotal)
            if let rem = manager.cooldownRemainingSeconds, rem > 0 {
                body = "[提示] 连接超时未完成协商（\(total)s 后恢复待命，剩余 \(rem)s）"
            } else {
                body = "[提示] 连接超时未完成协商"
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
        if line.contains("[生效]") || line.contains("[成功]") || line.contains("[就绪]") || line.contains("[ACCEPTED]") || line.contains("[ACTIVE]") || line.contains("[SUCCESS]") || line.contains("🎉") || line.contains("✅") {
            return Color.green
        }
        if line.contains("[握手]") || line.contains("[连接]") || line.contains("[启动]") || line.contains("[设备]") || line.contains("[注入]") || line.contains("[响应]") || line.contains("[路由]") || line.contains("[识别]") || line.contains("[自愈]") || line.contains("[PATCH]") || line.contains("[FORWARD]") || line.contains("🚀") || line.contains("🎯") {
            return Color.cyan
        }
        if line.contains("[提示]") || line.contains("[警告]") || line.contains("[准备]") || line.contains("[指引]") || line.contains("[诊断]") || line.contains("[WARNING]") || line.contains("[WAITING]") || line.contains("⚡️") || line.contains("⚠️") {
            return Color.yellow
        }
        if line.contains("[错误]") || line.contains("[失败]") || line.contains("[ERROR]") || line.contains("❌") || line.contains("Traceback") || line.contains("Error") {
            return Color.red
        }
        return Color.white.opacity(0.92)
    }
}
