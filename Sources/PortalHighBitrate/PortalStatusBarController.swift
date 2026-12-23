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

        AppLanguageManager.shared.$resolvedLanguage
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.lastRenderedTitle = nil
                self?.refreshVisibilityAndStatus()
            }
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
            return ("gamecontroller.fill", L("待命", "Idle"))
        case .autoBursting:
            if let s = manager.listenRemainingSeconds, s > 0 {
                return ("antenna.radiowaves.left.and.right", "\(s)s")
            }
            return ("antenna.radiowaves.left.and.right", L("握手", "Sync"))
        case .manualListening(let s):
            let rem = manager.listenRemainingSeconds ?? s
            return ("antenna.radiowaves.left.and.right", rem > 0 ? "\(rem)s" : L("握手", "Sync"))
        case .authorizing:
            return ("lock.shield", L("授权", "Auth"))
        case .starting:
            return ("gamecontroller.fill", L("启动", "Start"))
        case .stopping:
            return ("gamecontroller", L("停止", "Stop"))
        case .suspendedOutOfLAN:
            return ("wifi.slash", L("离家", "Away"))
        case .needsConfiguration:
            return ("exclamationmark.circle", L("待配置", "Setup"))
        case .deviceOffline:
            return ("moon.zzz", L("离线", "Offline"))
        case .alreadyStreamingHint:
            if let c = manager.cooldownRemainingSeconds, c > 0 {
                return ("arrow.clockwise", L("重连 \(c)s", "Retry \(c)s"))
            }
            return ("arrow.clockwise", L("重连", "Retry"))
        case .error:
            return ("exclamationmark.triangle", L("异常", "Error"))
        case .idle, .disabled:
            return ("gamecontroller", L("就绪", "Ready"))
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
        let statusLine = NSMenuItem(title: "\(L("状态：", "Status: "))\(badge)", action: nil, keyEquivalent: "")
        statusLine.isEnabled = false
        menu.addItem(statusLine)

        let detailLine = NSMenuItem(title: "\(L("目标码率：", "Bitrate: "))\(manager.targetBitrate.displayTitle) · \(L("网卡", "IF")) \(manager.selectedInterface)", action: nil, keyEquivalent: "")
        detailLine.isEnabled = false
        menu.addItem(detailLine)

        if !manager.sleepPreventionStatusText.isEmpty {
            let sleepLine = NSMenuItem(title: "\(L("防休眠：", "Keep-Awake: "))\(manager.sleepPreventionStatusText)", action: nil, keyEquivalent: "")
            sleepLine.isEnabled = false
            menu.addItem(sleepLine)
        }

        menu.addItem(NSMenuItem.separator())

        let openItem = NSMenuItem(title: L("打开主窗口", "Open Main Window"), action: #selector(handleOpenMainWindow), keyEquivalent: "")
        openItem.target = self
        menu.addItem(openItem)

        let bitrateItem = NSMenuItem(title: L("切换目标码率", "Target Bitrate"), action: nil, keyEquivalent: "")
        let bitrateSubmenu = NSMenu()
        let bitrateDisabled = manager.isStopping || (manager.isRunning && manager.engineState != .autoWatching)
        for profile in BitrateProfile.allCases {
            let item = NSMenuItem(title: profile.displayTitle, action: #selector(handleSelectBitrate(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = profile.rawValue
            item.state = (manager.targetBitrate == profile) ? .on : .off
            item.isEnabled = !bitrateDisabled
            bitrateSubmenu.addItem(item)
        }
        bitrateItem.submenu = bitrateSubmenu
        menu.addItem(bitrateItem)

        let autoToggleTitle = manager.autoWatchEnabled ? L("关闭自动增强", "Disable Auto-Watch") : L("开启自动增强", "Enable Auto-Watch")
        let autoToggleItem = NSMenuItem(title: autoToggleTitle, action: #selector(handleToggleAutoWatch), keyEquivalent: "")
        autoToggleItem.target = self
        menu.addItem(autoToggleItem)

        let restoreItem = NSMenuItem(title: L("恢复直连", "Restore Direct"), action: #selector(handleRestoreDirect), keyEquivalent: "")
        restoreItem.target = self
        restoreItem.isEnabled = !(manager.isRunning || manager.isStopping)
        menu.addItem(restoreItem)

        menu.addItem(NSMenuItem.separator())

        let updateItem = NSMenuItem(title: L("检查更新…", "Check for Updates…"), action: #selector(handleCheckUpdates), keyEquivalent: "")
        updateItem.target = self
        menu.addItem(updateItem)

        let quitItem = NSMenuItem(title: L("退出 Portal High Bitrate", "Quit Portal High Bitrate"), action: #selector(handleQuitApp), keyEquivalent: "q")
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
