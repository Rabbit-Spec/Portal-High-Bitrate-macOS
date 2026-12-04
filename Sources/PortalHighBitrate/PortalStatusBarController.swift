import AppKit
import Combine
import Foundation

/// 系统顶部状态栏（菜单栏）常驻状态指示与快捷菜单
/// 启动时一次性创建 NSStatusItem，运行期仅切换 isVisible 避免动态移除/重建导致 macOS 菜单栏不显示
@MainActor
public final class PortalStatusBarController: NSObject, NSMenuDelegate {
    public static let shared = PortalStatusBarController()

    private var statusItem: NSStatusItem?
    private let statusMenu = NSMenu()
    private var cancellables = Set<AnyCancellable>()

    private var lastRenderedTitle: String?
    private var lastRenderedSymbol: String?

    private override init() {
        super.init()
        statusMenu.delegate = self
    }

    public func start() {
        ensureStatusItemCreated()

        let manager = PortalRelayManager.shared
        cancellables.removeAll()

        manager.$engineState
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.refreshVisibilityAndStatus() }
            .store(in: &cancellables)

        manager.$autoWatchEnabled
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.refreshVisibilityAndStatus() }
            .store(in: &cancellables)

        manager.$targetBitrate
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.refreshVisibilityAndStatus() }
            .store(in: &cancellables)

        manager.$listenRemainingSeconds
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.refreshVisibilityAndStatus() }
            .store(in: &cancellables)

        manager.$cooldownRemainingSeconds
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.refreshVisibilityAndStatus() }
            .store(in: &cancellables)

        manager.$sleepPreventionStatusText
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.refreshVisibilityAndStatus() }
            .store(in: &cancellables)

        refreshVisibilityAndStatus()
    }

    public func stop() {
        cancellables.removeAll()
        if let item = statusItem {
            NSStatusBar.system.removeStatusItem(item)
            statusItem = nil
        }
        lastRenderedTitle = nil
        lastRenderedSymbol = nil
    }

    /// 窗口关闭转入后台前强制保证状态栏图标立即可见并完成绘制
    public func ensureVisibleForBackground() {
        ensureStatusItemCreated()
        updateButtonContent(for: PortalRelayManager.shared)
        if let item = statusItem {
            item.isVisible = true
            item.button?.needsDisplay = true
        }
    }

    public func refreshVisibilityAndStatus() {
        ensureStatusItemCreated()
        let manager = PortalRelayManager.shared
        let shouldShow = manager.autoWatchEnabled || !MainWindowController.shared.isWindowVisible

        guard let item = statusItem else { return }
        if shouldShow {
            updateButtonContent(for: manager)
        }
        if item.isVisible != shouldShow {
            item.isVisible = shouldShow
        }
    }

    private func ensureStatusItemCreated() {
        guard statusItem == nil else { return }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.behavior = []
        item.menu = statusMenu
        statusItem = item
        lastRenderedTitle = nil
        lastRenderedSymbol = nil
        updateButtonContent(for: PortalRelayManager.shared)
    }

    private func updateButtonContent(for manager: PortalRelayManager) {
        guard let button = statusItem?.button else { return }

        let (symbolName, compactText) = statusPresentation(for: manager)
        let titleString = " \(compactText)"

        if lastRenderedSymbol != symbolName {
            let config = NSImage.SymbolConfiguration(pointSize: 13, weight: .medium)
            if let img = NSImage(systemSymbolName: symbolName, accessibilityDescription: "Portal High Bitrate")?
                .withSymbolConfiguration(config) {
                img.isTemplate = true
                button.image = img
                button.imagePosition = .imageLeading
            }
            lastRenderedSymbol = symbolName
        }

        if lastRenderedTitle != titleString {
            button.font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
            button.title = titleString
            lastRenderedTitle = titleString
        }

        button.toolTip = "Portal High Bitrate · \(manager.engineState.subtitle(bitrateTag: manager.targetBitrate.shortTag))"
    }

    private func statusPresentation(for manager: PortalRelayManager) -> (symbol: String, text: String) {
        switch manager.engineState {
        case .enhancingActive(let tag):
            return ("sparkles", tag)
        case .autoWatching:
            if let c = manager.cooldownRemainingSeconds, c > 0 {
                return ("gamecontroller.fill", "\(c)s")
            }
            return ("gamecontroller.fill", "待命")
        case .autoBursting:
            if let s = manager.listenRemainingSeconds, s > 0 {
                return ("antenna.radiowaves.left.and.right", "\(s)s")
            }
            return ("antenna.radiowaves.left.and.right", "握手")
        case .manualListening(let s):
            let rem = manager.listenRemainingSeconds ?? s
            return ("antenna.radiowaves.left.and.right", rem > 0 ? "\(rem)s" : "握手")
        case .authorizing:
            return ("lock.shield", "授权")
        case .starting:
            return ("gamecontroller.fill", "启动")
        case .stopping:
            return ("gamecontroller", "停止")
        case .suspendedOutOfLAN:
            return ("wifi.slash", "离家")
        case .needsConfiguration:
            return ("exclamationmark.circle", "待配置")
        case .deviceOffline:
            return ("moon.zzz", "离线")
        case .alreadyStreamingHint:
            if let c = manager.cooldownRemainingSeconds, c > 0 {
                return ("arrow.clockwise", "重连 \(c)s")
            }
            return ("arrow.clockwise", "重连")
        case .error:
            return ("exclamationmark.triangle", "异常")
        case .idle, .disabled:
            return ("gamecontroller", "就绪")
        }
    }

    // MARK: - NSMenuDelegate

    public func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let manager = PortalRelayManager.shared

        let badge = manager.engineState.badgeText(
            listenRemaining: manager.listenRemainingSeconds,
            cooldownRemaining: manager.cooldownRemainingSeconds
        )
        let statusLine = NSMenuItem(title: "状态：\(badge)", action: nil, keyEquivalent: "")
        statusLine.isEnabled = false
        menu.addItem(statusLine)

        let detailLine = NSMenuItem(title: "目标码率：\(manager.targetBitrate.rawValue) · 网卡 \(manager.selectedInterface)", action: nil, keyEquivalent: "")
        detailLine.isEnabled = false
        menu.addItem(detailLine)

        if !manager.sleepPreventionStatusText.isEmpty {
            let sleepLine = NSMenuItem(title: "防休眠：\(manager.sleepPreventionStatusText)", action: nil, keyEquivalent: "")
            sleepLine.isEnabled = false
            menu.addItem(sleepLine)
        }

        menu.addItem(NSMenuItem.separator())

        let openItem = NSMenuItem(title: "打开主窗口", action: #selector(handleOpenMainWindow), keyEquivalent: "")
        openItem.target = self
        menu.addItem(openItem)

        let bitrateItem = NSMenuItem(title: "切换目标码率", action: nil, keyEquivalent: "")
        let bitrateSubmenu = NSMenu()
        let bitrateDisabled = manager.isStopping || (manager.isRunning && manager.engineState != .autoWatching)
        for profile in BitrateProfile.allCases {
            let item = NSMenuItem(title: profile.rawValue, action: #selector(handleSelectBitrate(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = profile.rawValue
            item.state = (manager.targetBitrate == profile) ? .on : .off
            item.isEnabled = !bitrateDisabled
            bitrateSubmenu.addItem(item)
        }
        bitrateItem.submenu = bitrateSubmenu
        menu.addItem(bitrateItem)

        let autoToggleTitle = manager.autoWatchEnabled ? "关闭自动增强" : "开启自动增强"
        let autoToggleItem = NSMenuItem(title: autoToggleTitle, action: #selector(handleToggleAutoWatch), keyEquivalent: "")
        autoToggleItem.target = self
        menu.addItem(autoToggleItem)

        let restoreItem = NSMenuItem(title: "恢复直连", action: #selector(handleRestoreDirect), keyEquivalent: "")
        restoreItem.target = self
        restoreItem.isEnabled = !(manager.isRunning || manager.isStopping)
        menu.addItem(restoreItem)

        menu.addItem(NSMenuItem.separator())

        let updateItem = NSMenuItem(title: "检查更新…", action: #selector(handleCheckUpdates), keyEquivalent: "")
        updateItem.target = self
        menu.addItem(updateItem)

        let quitItem = NSMenuItem(title: "退出 Portal High Bitrate", action: #selector(handleQuitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)
    }

    @objc private func handleOpenMainWindow() {
        MainWindowController.shared.showWindow()
    }

    @objc private func handleSelectBitrate(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let profile = BitrateProfile(rawValue: raw) else { return }
        PortalRelayManager.shared.setTargetBitrate(profile)
    }

    @objc private func handleToggleAutoWatch() {
        let manager = PortalRelayManager.shared
        manager.setAutoWatchEnabled(!manager.autoWatchEnabled)
        refreshVisibilityAndStatus()
    }

    @objc private func handleRestoreDirect() {
        PortalRelayManager.shared.restoreNetworkDirect()
    }

    @objc private func handleCheckUpdates() {
        MainWindowController.shared.showWindow()
        AppUpdateManager.shared.checkForUpdates(userInitiated: true)
    }

    @objc private func handleQuitApp() {
        NSApp.terminate(nil)
    }
}
