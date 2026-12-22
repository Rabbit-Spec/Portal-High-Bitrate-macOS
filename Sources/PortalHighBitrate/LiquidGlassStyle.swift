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

public enum StudioSegmentSize {
    case large
    case regular
    case compact

    var height: CGFloat {
        switch self {
        case .large: return 30
        case .regular: return 26
        case .compact: return 22
        }
    }

    var fontSize: CGFloat {
        switch self {
        case .large: return 13
        case .regular: return 12
        case .compact: return 11
        }
    }

    var iconSize: CGFloat {
        switch self {
        case .large: return 12
        case .regular: return 11
        case .compact: return 10
        }
    }

    var horizontalPadding: CGFloat {
        switch self {
        case .large: return 16
        case .regular: return 10
        case .compact: return 8
        }
    }
}

/// 统一单选分段轨道容器
public struct StudioSegmentedTrack<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    private let spacing: CGFloat
    private let expand: Bool
    private let content: () -> Content

    public init(
        spacing: CGFloat = 2,
        expand: Bool = false,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.spacing = spacing
        self.expand = expand
        self.content = content
    }

    public var body: some View {
        HStack(spacing: spacing) {
            content()
        }
        .padding(3)
        .frame(maxWidth: expand ? .infinity : nil)
        .background(
            Capsule(style: .continuous)
                .fill(colorScheme == .dark ? Color.white.opacity(0.06) : Color.black.opacity(0.045))
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(
                            colorScheme == .dark ? Color.white.opacity(0.09) : Color.black.opacity(0.07),
                            lineWidth: 0.6
                        )
                )
        )
    }
}

/// 分段轨道内的单选胶囊按钮
public struct StudioSegmentPill: View {
    @Environment(\.colorScheme) private var colorScheme
    private let title: String
    private let icon: String?
    private let iconTint: Color?
    private let dotColor: Color?
    private let badge: String?
    private let badgeTint: Color?
    private let secondaryBadge: String?
    private let isSelected: Bool
    private let accentColor: Color?
    private let size: StudioSegmentSize
    private let expand: Bool
    private let isDisabled: Bool
    private let action: () -> Void

    public init(
        title: String,
        icon: String? = nil,
        iconTint: Color? = nil,
        dotColor: Color? = nil,
        badge: String? = nil,
        badgeTint: Color? = nil,
        secondaryBadge: String? = nil,
        isSelected: Bool,
        accentColor: Color? = nil,
        size: StudioSegmentSize = .regular,
        expand: Bool = false,
        isDisabled: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.icon = icon
        self.iconTint = iconTint
        self.dotColor = dotColor
        self.badge = badge
        self.badgeTint = badgeTint
        self.secondaryBadge = secondaryBadge
        self.isSelected = isSelected
        self.accentColor = accentColor
        self.size = size
        self.expand = expand
        self.isDisabled = isDisabled
        self.action = action
    }

    private var selectedForeground: Color {
        if accentColor != nil {
            return .white
        }
        return colorScheme == .dark ? Color.black : Color.white
    }

    private var unselectedForeground: Color {
        colorScheme == .dark ? Color.white.opacity(0.72) : Color.black.opacity(0.62)
    }

    private var selectedFill: Color {
        if let accentColor {
            return accentColor.opacity(colorScheme == .dark ? 0.88 : 0.94)
        }
        return colorScheme == .dark ? Color.white : Color(white: 0.15)
    }

    public var body: some View {
        Button {
            withAnimation(.easeInOut(duration: 0.15)) {
                action()
            }
        } label: {
            HStack(spacing: 4.5) {
                if let dotColor {
                    Circle()
                        .fill(isSelected && accentColor != nil ? Color.white.opacity(0.92) : dotColor)
                        .frame(width: 6, height: 6)
                }

                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: size.iconSize, weight: .semibold))
                        .foregroundStyle(isSelected ? selectedForeground : (iconTint ?? unselectedForeground))
                }

                Text(title)
                    .font(.system(size: size.fontSize, weight: isSelected ? .bold : .medium, design: .rounded))
                    .foregroundStyle(isSelected ? selectedForeground : unselectedForeground)
                    .lineLimit(1)

                if let badge, !badge.isEmpty {
                    let bFg: Color = {
                        if isSelected && accentColor != nil {
                            return .white
                        }
                        if let badgeTint {
                            return badgeTint
                        }
                        return isSelected ? selectedForeground.opacity(0.82) : unselectedForeground
                    }()
                    let bBg: Color = {
                        if isSelected && accentColor != nil {
                            return Color.white.opacity(0.22)
                        }
                        if let badgeTint {
                            return badgeTint.opacity(isSelected ? 0.22 : 0.15)
                        }
                        return isSelected
                            ? (colorScheme == .dark ? Color.black.opacity(0.12) : Color.white.opacity(0.18))
                            : (colorScheme == .dark ? Color.white.opacity(0.09) : Color.black.opacity(0.06))
                    }()
                    Text(badge)
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(bFg)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(Capsule(style: .continuous).fill(bBg))
                        .lineLimit(1)
                }

                if let secondaryBadge, !secondaryBadge.isEmpty {
                    Text(secondaryBadge)
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundStyle(isSelected ? selectedForeground.opacity(0.72) : unselectedForeground.opacity(0.85))
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, size.horizontalPadding)
            .frame(maxWidth: expand ? .infinity : nil)
            .frame(height: size.height)
            .background(
                Capsule(style: .continuous)
                    .fill(isSelected ? selectedFill : Color.clear)
            )
            .contentShape(Capsule(style: .continuous))
        }
        .buttonStyle(.plain)
        .pointingHandOnHover()
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.55 : 1.0)
    }
}
