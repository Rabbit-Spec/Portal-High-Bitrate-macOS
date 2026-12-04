import SwiftUI
import AppKit

/// 自适应深浅色 Liquid Glass 主题配色（对齐 SysPulse 主窗口设计规范）
public struct LiquidGlassTheme: Sendable {
    public let colorScheme: ColorScheme
    public var isLight: Bool { colorScheme != .dark }

    public init(colorScheme: ColorScheme) {
        self.colorScheme = colorScheme
    }

    public var primaryText: Color {
        colorScheme == .dark ? Color.white : Color(red: 0.08, green: 0.10, blue: 0.14)
    }

    public var secondaryText: Color {
        colorScheme == .dark ? Color.white.opacity(0.65) : Color(red: 0.32, green: 0.36, blue: 0.44)
    }

    public var dividerColor: Color {
        colorScheme == .dark ? Color.white.opacity(0.10) : Color.black.opacity(0.08)
    }

    public var cardFill: Color {
        colorScheme == .dark
            ? Color(red: 0.15, green: 0.17, blue: 0.22).opacity(0.84)
            : Color.white.opacity(0.90)
    }

    public var cardBorder: Color {
        colorScheme == .dark ? Color.white.opacity(0.16) : Color.black.opacity(0.09)
    }

    /// 主窗口卡片通透背景样式（配合底层单层 `.behindWindow` 毛玻璃）
    public var studioCardFill: Color {
        colorScheme == .dark
            ? Color.white.opacity(0.04)
            : Color.white.opacity(0.65)
    }

    public var studioCardBorder: Color {
        colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.06)
    }

    public var studioCardHoverBorder: Color {
        colorScheme == .dark ? Color.white.opacity(0.22) : Color.black.opacity(0.14)
    }

    public var pillFill: Color {
        colorScheme == .dark ? Color.white.opacity(0.09) : Color.black.opacity(0.05)
    }

    public func studioBackdropTintColors() -> [Color] {
        if colorScheme == .dark {
            return [
                Color(red: 0.05, green: 0.08, blue: 0.13).opacity(0.32),
                Color(red: 0.03, green: 0.05, blue: 0.09).opacity(0.42)
            ]
        } else {
            return [
                Color(red: 0.95, green: 0.97, blue: 1.00).opacity(0.26),
                Color(red: 0.89, green: 0.93, blue: 0.98).opacity(0.34)
            ]
        }
    }
}

/// 单层环境色罩（配合 MainWindowController 底层 NSVisualEffectView，不遮挡系统红绿灯）
public struct WindowLiquidBackdrop: View {
    let theme: LiquidGlassTheme

    public init(theme: LiquidGlassTheme) {
        self.theme = theme
    }

    public var body: some View {
        LinearGradient(
            colors: theme.studioBackdropTintColors(),
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .allowsHitTesting(false)
    }
}

/// 在失焦下仍保留明确激活色调的纯 SwiftUI 开关（对齐 SysPulse）
public struct AlwaysTintedSwitchToggleStyle: ToggleStyle {
    let tint: Color
    @Environment(\.colorScheme) private var colorScheme

    public init(tint: Color) {
        self.tint = tint
    }

    public func makeBody(configuration: Configuration) -> some View {
        let isOn = configuration.isOn
        let offTrackColor = colorScheme == .dark ? Color.white.opacity(0.20) : Color.black.opacity(0.16)
        let strokeColor = isOn
            ? Color.white.opacity(0.22)
            : (colorScheme == .dark ? Color.white.opacity(0.12) : Color.black.opacity(0.10))

        Button {
            configuration.isOn.toggle()
        } label: {
            ZStack(alignment: isOn ? .trailing : .leading) {
                Capsule()
                    .fill(isOn ? tint : offTrackColor)
                    .overlay(
                        Capsule()
                            .strokeBorder(strokeColor, lineWidth: 0.6)
                    )

                Circle()
                    .fill(Color.white)
                    .frame(width: 14, height: 14)
                    .shadow(color: Color.black.opacity(0.24), radius: 1.5, x: 0, y: 0.5)
                    .padding(2)
            }
            .frame(width: 32, height: 18)
            .contentShape(Capsule())
            .animation(.spring(response: 0.22, dampingFraction: 0.82), value: isOn)
        }
        .buttonStyle(.plain)
        .pointingHandOnHover()
    }
}

/// 鼠标悬停时切换为手指光标（兼容 macOS 13–26）
public struct PointingHandCursorModifier: ViewModifier {
    public init() {}

    public func body(content: Content) -> some View {
        if #available(macOS 15.0, *) {
            content
                .pointerStyle(.link)
        } else {
            content
                .onContinuousHover { phase in
                    switch phase {
                    case .active:
                        NSCursor.pointingHand.set()
                    case .ended:
                        NSCursor.arrow.set()
                    }
                }
        }
    }
}

public extension View {
    func pointingHandOnHover() -> some View {
        modifier(PointingHandCursorModifier())
    }
}
