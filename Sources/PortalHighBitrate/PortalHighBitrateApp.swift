import SwiftUI
import AppKit

@main
struct PortalHighBitrateEntry {
    @MainActor private static var retainedDelegate: PortalAppDelegate?

    @MainActor
    static func main() {
        let args = CommandLine.arguments
        if args.count >= 3 && args[1] == "--generate-icons" {
            do {
                try AppIconRenderer.generateIconset(at: args[2])
                exit(0)
            } catch {
                fputs("Failed to generate iconset: \(error)\n", stderr)
                exit(1)
            }
        }
        if args.count >= 3 && args[1] == "--export-appicon" {
            do {
                try AppIconRenderer.exportAppIconPNG(to: args[2], pixelSize: 1024, isDark: false)
                exit(0)
            } catch {
                fputs("Failed to export appicon: \(error)\n", stderr)
                exit(1)
            }
        }

        let app = NSApplication.shared
        let delegate = PortalAppDelegate()
        retainedDelegate = delegate
        app.delegate = delegate
        app.setActivationPolicy(.regular)
        app.run()
    }
}

@MainActor
public final class AppNavigationState: ObservableObject {
    public static let shared = AppNavigationState()
    @Published public var selectedTab: AppTab = .booster
    @Published public var hoveredTopTab: AppTab? = nil
    @Published public var isIconMenuPresented: Bool = false
    @Published public var isUpdateModalPresented: Bool = false

    public func openUpdateModal() {
        isIconMenuPresented = false
        isUpdateModalPresented = true
    }

    public func closeUpdateModal() {
        isUpdateModalPresented = false
    }
}

@MainActor
final class PortalAppDelegate: NSObject, NSApplicationDelegate {
    private var sleepObservers: [NSObjectProtocol] = []
    private var wakeResumeWorkItem: DispatchWorkItem?
    private var isSystemAsleep: Bool = false

    func applicationWillFinishLaunching(_ notification: Notification) {
        setupMainMenu()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupMainMenu()
        PortalAppIconManager.shared.startObservingSystemAppearance()
        PortalStatusBarController.shared.start()

        let wsCenter = NSWorkspace.shared.notificationCenter

        let sleepObserver = wsCenter.addObserver(
            forName: NSWorkspace.willSleepNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.handleWillSleep()
            }
        }

        let powerOffObserver = wsCenter.addObserver(
            forName: NSWorkspace.willPowerOffNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.handleWillSleep()
            }
        }

        let wakeObserver = wsCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.handleDidWake()
            }
        }

        sleepObservers = [sleepObserver, powerOffObserver, wakeObserver]

        DispatchQueue.main.async {
            MainWindowController.shared.showWindow()
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 4.0) {
            AppUpdateManager.shared.checkForUpdatesIfScheduledSlotDue()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            MainWindowController.shared.showWindow()
        }
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        !PortalRelayManager.shared.autoWatchEnabled
    }

    func applicationWillTerminate(_ notification: Notification) {
        for observer in sleepObservers {
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
        }
        sleepObservers.removeAll()
        wakeResumeWorkItem?.cancel()
        wakeResumeWorkItem = nil
        PortalStatusBarController.shared.stop()
        PortalRelayManager.shared.stopRelaySynchronouslyForTermination()
    }

    // MARK: - 原生 macOS 顶部菜单栏

    private func setupMainMenu() {
        let mainMenu = NSMenu()

        // 1. 应用主菜单
        let appMenuItem = NSMenuItem()
        mainMenu.addItem(appMenuItem)
        let appMenu = NSMenu(title: "Portal High Bitrate")

        let aboutItem = NSMenuItem(title: "关于应用", action: #selector(menuOpenAbout), keyEquivalent: "")
        aboutItem.target = self
        appMenu.addItem(aboutItem)

        let updateItem = NSMenuItem(title: "检查更新…", action: #selector(menuCheckUpdates), keyEquivalent: "")
        updateItem.target = self
        appMenu.addItem(updateItem)

        appMenu.addItem(NSMenuItem.separator())
        appMenu.addItem(NSMenuItem(title: "隐藏 Portal High Bitrate", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h"))
        let hideOthers = NSMenuItem(title: "隐藏其他", action: #selector(NSApplication.hideOtherApplications(_:)), keyEquivalent: "h")
        hideOthers.keyEquivalentModifierMask = [.command, .option]
        appMenu.addItem(hideOthers)
        appMenu.addItem(NSMenuItem(title: "全部显示", action: #selector(NSApplication.unhideAllApplications(_:)), keyEquivalent: ""))
        appMenu.addItem(NSMenuItem.separator())
        appMenu.addItem(NSMenuItem(title: "退出 Portal High Bitrate", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        appMenuItem.submenu = appMenu

        // 2. 编辑菜单（保证 IP 输入框复制粘贴快捷键可用）
        let editMenuItem = NSMenuItem()
        mainMenu.addItem(editMenuItem)
        let editMenu = NSMenu(title: "编辑")
        editMenu.addItem(NSMenuItem(title: "撤销", action: Selector(("undo:")), keyEquivalent: "z"))
        editMenu.addItem(NSMenuItem(title: "重做", action: Selector(("redo:")), keyEquivalent: "Z"))
        editMenu.addItem(NSMenuItem.separator())
        editMenu.addItem(NSMenuItem(title: "剪切", action: #selector(NSText.cut(_:)), keyEquivalent: "x"))
        editMenu.addItem(NSMenuItem(title: "拷贝", action: #selector(NSText.copy(_:)), keyEquivalent: "c"))
        editMenu.addItem(NSMenuItem(title: "粘贴", action: #selector(NSText.paste(_:)), keyEquivalent: "v"))
        editMenu.addItem(NSMenuItem(title: "全选", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a"))
        editMenuItem.submenu = editMenu

        // 3. 窗口菜单
        let windowMenuItem = NSMenuItem()
        mainMenu.addItem(windowMenuItem)
        let windowMenu = NSMenu(title: "窗口")
        windowMenu.addItem(NSMenuItem(title: "关闭窗口", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w"))
        windowMenu.addItem(NSMenuItem(title: "最小化", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m"))
        windowMenu.addItem(NSMenuItem(title: "缩放", action: #selector(NSWindow.performZoom(_:)), keyEquivalent: ""))
        windowMenuItem.submenu = windowMenu
        NSApp.windowsMenu = windowMenu

        NSApp.mainMenu = mainMenu
    }

    @objc private func menuOpenAbout() {
        MainWindowController.shared.showWindow(tab: .about)
        AppNavigationState.shared.isUpdateModalPresented = false
    }

    @objc private func menuCheckUpdates() {
        MainWindowController.shared.showWindow()
        AppUpdateManager.shared.checkForUpdates(userInitiated: true)
    }

    private func handleWillSleep() {
        wakeResumeWorkItem?.cancel()
        wakeResumeWorkItem = nil
        guard !isSystemAsleep else { return }
        isSystemAsleep = true
        PortalRelayManager.shared.isSystemAsleep = true
        PortalRelayManager.shared.handleWillSleep()
        AppUpdateManager.shared.pauseForSleep()
    }

    private func handleDidWake() {
        isSystemAsleep = false
        PortalRelayManager.shared.isSystemAsleep = false
        wakeResumeWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            Task { @MainActor [weak self] in
                guard let self, !self.isSystemAsleep else { return }
                PortalRelayManager.shared.resumeFromWake()
                AppUpdateManager.shared.resumeFromWake()
            }
        }
        wakeResumeWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5, execute: work)
    }
}
