import SwiftUI
import AppKit

public struct AboutPortalView: View {
    @Environment(\.colorScheme) private var colorScheme
    let theme: LiquidGlassTheme

    public init(theme: LiquidGlassTheme = LiquidGlassTheme(colorScheme: .dark)) {
        self.theme = theme
    }

    public var body: some View {
        ScrollView(.vertical, showsIndicators: true) {
            VStack(spacing: 16) {
                PortalAppIconView(size: 80, forcedColorScheme: colorScheme)
                    .padding(.top, 16)

                VStack(spacing: 5) {
                    Text("Portal High Bitrate")
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .foregroundStyle(theme.primaryText)

                    Text("专为 macOS 打造的 PS Portal 局域网高码率串流增强工具")
                        .font(.system(size: 12.5, weight: .medium, design: .rounded))
                        .foregroundStyle(theme.secondaryText)

                    HStack(spacing: 8) {
                        Text(AppEnvironmentInfo.fullVersionDisplay)
                            .font(.system(size: 11, weight: .regular, design: .monospaced))
                            .foregroundStyle(theme.secondaryText.opacity(0.85))

                        Text("Universal · arm64 & x86_64")
                            .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(Color.cyan)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2.5)
                            .background(Capsule().fill(Color.cyan.opacity(0.12)))
                    }
                    .padding(.top, 2)
                }

                VStack(spacing: 10) {
                    aboutRow(
                        label: "作者",
                        value: "Rabbit-Spec",
                        link: "https://github.com/Rabbit-Spec"
                    )
                    Divider().overlay(theme.dividerColor.opacity(0.5))
                    aboutRow(
                        label: "Bilibili 频道",
                        value: "汤圆_Lyric",
                        link: "https://space.bilibili.com/7135720"
                    )
                    Divider().overlay(theme.dividerColor.opacity(0.5))
                    aboutRow(
                        label: "项目地址",
                        value: "Rabbit-Spec/Portal-High-Bitrate-macOS",
                        link: "https://github.com/Rabbit-Spec/Portal-High-Bitrate-macOS"
                    )
                    Divider().overlay(theme.dividerColor.opacity(0.5))
                    aboutRow(
                        label: "核心协议上游",
                        value: "atameric/ps5-portal-high-bitrate",
                        link: "https://github.com/atameric/ps5-portal-high-bitrate"
                    )
                    Divider().overlay(theme.dividerColor.opacity(0.5))
                    aboutRow(
                        label: "硬件平台",
                        value: "\(AppEnvironmentInfo.architectureDescription) · \(AppEnvironmentInfo.hardwareModel)"
                    )
                    Divider().overlay(theme.dividerColor.opacity(0.5))
                    aboutRow(
                        label: "系统版本",
                        value: AppEnvironmentInfo.macOSVersionDescription
                    )
                }
                .padding(16)
                .frame(maxWidth: 500)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(theme.studioCardFill)
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .strokeBorder(theme.studioCardBorder, lineWidth: 0.8)
                        )
                )

                Text("© 2026 Rabbit-Spec. All rights reserved.")
                    .font(.system(size: 11))
                    .foregroundStyle(theme.secondaryText.opacity(0.75))
                    .padding(.top, 2)
                    .padding(.bottom, 16)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .padding(.horizontal, 24)
        }
    }

    private func aboutRow(label: String, value: String, link: String? = nil) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(theme.secondaryText)
            Spacer()
            if let link, let url = URL(string: link) {
                Button {
                    NSWorkspace.shared.open(url)
                } label: {
                    HStack(spacing: 4) {
                        Text(value)
                            .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                        Image(systemName: "arrow.up.right.square.fill")
                            .font(.system(size: 11))
                    }
                    .foregroundStyle(theme.primaryText)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .pointingHandOnHover()
                .help("在浏览器中打开 \(link)")
            } else {
                Text(value)
                    .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(theme.primaryText)
            }
        }
    }
}
