import SwiftUI
import AppKit

/// 原生 AppKit 主窗口控制器（对齐 SysPulse MainStudioWindowController）
/// 底层单层 NSVisualEffectView(.headerView/.behindWindow) + 上层 NSHostingView，保证系统红绿灯完整显示
@MainActor
public final class MainWindowController: NSObject, NSWindowDelegate {
    public static let shared = MainWindowController()

    private var window: NSWindow?
    public private(set) var isWindowVisible: Bool = false

    private override init() {
        super.init()
    }

    public func showWindow(tab: AppTab? = nil) {
        if let tab {
            AppNavigationState.shared.selectedTab = tab
        }

        let defaultWidth: CGFloat = 1200
        let defaultHeight: CGFloat = 822

        let targetScreen: NSScreen = {
            let mouseLoc = NSEvent.mouseLocation
            if let screenUnderMouse = NSScreen.screens.first(where: { NSMouseInRect(mouseLoc, $0.frame, false) }) {
                return screenUnderMouse
            }
            return NSScreen.main ?? NSScreen.screens.first ?? NSScreen()
        }()

        let screenRect = targetScreen.visibleFrame
        let centerX = screenRect.origin.x + max(0, (screenRect.width - defaultWidth) / 2.0)
        let centerY = screenRect.origin.y + max(0, (screenRect.height - defaultHeight) / 2.0)
        let centeredRect = NSRect(x: centerX, y: centerY, width: defaultWidth, height: defaultHeight)

        if window == nil {
            let containerView = NSView(frame: NSRect(x: 0, y: 0, width: defaultWidth, height: defaultHeight))
            containerView.autoresizesSubviews = true

            let backdropView = MainBackdropNSVisualEffectView(frame: containerView.bounds)
            backdropView.translatesAutoresizingMaskIntoConstraints = true
            backdropView.autoresizingMask = [.width, .height]
            containerView.addSubview(backdropView)

            let hostingView = NSHostingView(rootView: PortalMainView(navState: AppNavigationState.shared))
            hostingView.sizingOptions = []
            hostingView.translatesAutoresizingMaskIntoConstraints = true
            hostingView.autoresizingMask = [.width, .height]
            hostingView.frame = containerView.bounds
            containerView.addSubview(hostingView)

            let newWindow = NSWindow(
                contentRect: centeredRect,
                styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                backing: .buffered,
                defer: false
            )
            newWindow.title = "Portal High Bitrate"
            newWindow.titlebarAppearsTransparent = true
            newWindow.titleVisibility = .hidden
            newWindow.titlebarSeparatorStyle = .none
            newWindow.isMovableByWindowBackground = true
            newWindow.isOpaque = false
            newWindow.backgroundColor = .clear
            newWindow.collectionBehavior = [.managed, .participatesInCycle, .fullScreenPrimary, .moveToActiveSpace]
            newWindow.isReleasedWhenClosed = false
            newWindow.delegate = self
            newWindow.contentView = containerView
            newWindow.minSize = NSSize(width: defaultWidth, height: defaultHeight)
            newWindow.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
            newWindow.setFrame(centeredRect, display: true)
            self.window = newWindow
        }

        isWindowVisible = true

        if let win = window {
            win.minSize = NSSize(width: defaultWidth, height: defaultHeight)
            win.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
            if !win.isVisible {
                win.setFrame(centeredRect, display: true)
            }
        }

        if NSApp.activationPolicy() != .regular {
            NSApp.setActivationPolicy(.regular)
        }
        PortalAppIconManager.shared.applyCurrentAppearanceIcon(force: true)

        if let win = self.window {
            win.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
        }

        PortalStatusBarController.shared.refreshVisibilityAndStatus()
    }

    public func closeWindowIfOpen() {
        window?.performClose(nil)
    }

    public func windowWillResize(_ sender: NSWindow, to frameSize: NSSize) -> NSSize {
        NSSize(
            width: max(1200, frameSize.width),
            height: max(822, frameSize.height)
        )
    }

    public func windowWillClose(_ notification: Notification) {
        isWindowVisible = false
        let closingWindow = notification.object as? NSWindow ?? self.window

        if PortalRelayManager.shared.autoWatchEnabled {
            // 先确保状态栏图标已显示并完成绘制，再于下一拍切回轻量菜单栏常驻模式
            PortalStatusBarController.shared.ensureVisibleForBackground()

            DispatchQueue.main.async { [weak self, weak closingWindow] in
                guard let self, !self.isWindowVisible else { return }
                if let win = closingWindow {
                    win.orderOut(nil)
                    win.contentView = nil
                    win.delegate = nil
                    if self.window === win {
                        self.window = nil
                    }
                }
                if !PortalRelayManager.shared.isScanningDevices {
                    LanOuiDatabase.shared.unloadMemoryCache()
                }
                NSApp.setActivationPolicy(.accessory)
                NSApp.deactivate()
                PortalStatusBarController.shared.ensureVisibleForBackground()
            }
        } else {
            NSApp.terminate(nil)
        }
    }
}

/// 单层 `.headerView` 窗口后背景模糊宿主视图（失焦时暂停桌面采样）
private final class MainBackdropNSVisualEffectView: NSVisualEffectView {
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        configureBlur()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        configureBlur()
    }

    private func configureBlur() {
        wantsLayer = true
        blendingMode = .behindWindow
        state = .followsWindowActiveState
        material = .headerView
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        material = .headerView
    }
}
