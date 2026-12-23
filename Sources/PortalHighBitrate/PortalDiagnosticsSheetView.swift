import SwiftUI
import AppKit

struct PortalDiagnosticsSheetView: View {
    @ObservedObject var manager: PortalRelayManager
    @ObservedObject var diagManager = PortalDiagnosticsManager.shared
    @ObservedObject private var lang = AppLanguageManager.shared
    let theme: LiquidGlassTheme
    let contentW: CGFloat
    let contentH: CGFloat
    @Environment(\.colorScheme) private var colorScheme
    @State private var copiedNotice = false

    private let envColumns = [
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8)
    ]

    var body: some View {
        let _ = lang.resolvedLanguage
        VStack(spacing: 12) {
            diagnosticsHeroHeaderCard
                .frame(width: contentW)

            HStack(alignment: .top, spacing: 12) {
                VStack(spacing: 12) {
                    environmentSectionCard
                    traceSectionCard
                    diagnosticsTargetCard
                }
                .frame(width: round(contentW * 0.56))
                .frame(maxHeight: .infinity, alignment: .topLeading)

                diagnosticsEventsCard
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            .frame(width: contentW)
            .frame(maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(width: contentW, height: contentH, alignment: .topLeading)
        .foregroundStyle(theme.primaryText)
        .onAppear {
            diagManager.runEnvironmentCheck(manager: manager)
        }
        .onDisappear {
            if diagManager.isTracing {
                diagManager.stopTrace(manager: manager, userInitiated: true)
            }
        }
    }

    // MARK: - 顶部一体化 Hero 控制条（对齐 boosterWorkstation）

    private var diagnosticsHeroHeaderCard: some View {
        HStack(alignment: .center, spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: colorScheme == .dark
                                ? [Color.blue.opacity(0.38), Color.cyan.opacity(0.22)]
                                : [Color.blue.opacity(0.18), Color.cyan.opacity(0.10)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .strokeBorder(Color.blue.opacity(colorScheme == .dark ? 0.45 : 0.28), lineWidth: 0.9)
                    )
                Image(systemName: "stethoscope")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(colorScheme == .dark ? Color.cyan : Color.blue)
            }
            .frame(width: 52, height: 52)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(L("连接诊断", "Connection Diagnostics"))
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundStyle(theme.primaryText)
                        .lineLimit(1)

                    Text("\(manager.selectedInterface) · \(manager.targetBitrate.shortTag) · \(manager.relayMode.shortLabel)")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(Color.blue)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Color.blue.opacity(0.12)))
                        .fixedSize(horizontal: true, vertical: false)

                    heroStatusBadge
                        .fixedSize(horizontal: true, vertical: false)
                }

                HStack(spacing: 6) {
                    Image(systemName: heroSubtitleIcon)
                        .font(.system(size: 11))
                        .foregroundStyle(heroSubtitleColor)
                    Text(heroSubtitleText)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(heroSubtitleIsWarning ? Color.orange : theme.primaryText.opacity(0.88))
                        .lineLimit(1)
                }
            }
            .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 10) {
                Button {
                    diagManager.runEnvironmentCheck(manager: manager)
                } label: {
                    HStack(spacing: 5) {
                        if diagManager.isCheckingEnv {
                            ProgressView().controlSize(.mini)
                        } else {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 12))
                        }
                        Text(diagManager.isCheckingEnv ? L("检查中…", "Checking…") : L("重新检查", "Recheck"))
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
                .disabled(diagManager.isCheckingEnv)

                Button {
                    copyDiagnosticReport()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: copiedNotice ? "checkmark.circle.fill" : "doc.on.doc")
                            .font(.system(size: 12))
                            .foregroundStyle(copiedNotice ? Color.green : theme.secondaryText)
                        Text(copiedNotice ? L("已复制", "Copied") : L("复制诊断信息", "Copy Diagnostics"))
                            .font(.system(size: 12, weight: .medium))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .foregroundStyle(copiedNotice ? Color.green : theme.secondaryText)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(
                        Capsule()
                            .fill(copiedNotice
                                  ? Color.green.opacity(0.14)
                                  : (colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.05)))
                            .overlay(Capsule().strokeBorder(copiedNotice ? Color.green.opacity(0.35) : theme.studioCardBorder, lineWidth: 0.8))
                    )
                }
                .buttonStyle(.plain)
                .pointingHandOnHover()

                Button {
                    if diagManager.isTracing {
                        diagManager.stopTrace(manager: manager, userInitiated: true)
                    } else {
                        diagManager.startTrace(manager: manager)
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: diagManager.isTracing ? "stop.fill" : "play.fill")
                            .font(.system(size: 13, weight: .bold))
                        Text(diagManager.isTracing ? L("停止诊断", "Stop") : L("开始诊断", "Start Diagnostics"))
                            .font(.system(size: 13.5, weight: .bold, design: .rounded))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 9)
                    .background(
                        Capsule()
                            .fill(
                                diagManager.isTracing
                                    ? Color.red.opacity(0.85)
                                    : (colorScheme == .dark ? Color.white : Color(white: 0.15))
                            )
                    )
                    .foregroundStyle(
                        diagManager.isTracing
                            ? Color.white
                            : (colorScheme == .dark ? Color.black : Color.white)
                    )
                }
                .buttonStyle(.plain)
                .pointingHandOnHover()
                .disabled(!diagManager.isTracing && manager.isStreamActive)
                .opacity((!diagManager.isTracing && manager.isStreamActive) ? 0.45 : 1.0)
            }
            .fixedSize(horizontal: true, vertical: false)
            .layoutPriority(1)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(theme.studioCardFill)
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(theme.studioCardBorder, lineWidth: 0.8))
        )
    }

    private var heroStatusBadge: some View {
        let (label, tint): (String, Color) = {
            if diagManager.isTracing {
                return (L("诊断中 (\(diagManager.remainingSeconds)s)", "Tracing (\(diagManager.remainingSeconds)s)"), .blue)
            }
            if let verdict = diagManager.traceVerdict {
                switch verdict.severity {
                case .pass: return (L("已通过", "Passed"), .green)
                case .warn: return (L("警告", "Warning"), .orange)
                case .fail: return (L("异常", "Failed"), .red)
                default: break
                }
            }
            if diagManager.isCheckingEnv {
                return (L("环境检查中…", "Checking…"), .orange)
            }
            return (L("就绪", "Ready"), .green)
        }()
        return HStack(spacing: 6) {
            Circle()
                .fill(tint)
                .frame(width: 7, height: 7)
            Text(label)
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(tint)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(Capsule().fill(tint.opacity(0.13)))
    }

    private var heroSubtitleIsWarning: Bool {
        (manager.isStreamActive && !diagManager.isTracing) || diagManager.traceStatusMessage != nil
    }

    private var heroSubtitleIcon: String {
        if heroSubtitleIsWarning { return "exclamationmark.triangle.fill" }
        if diagManager.isTracing { return "antenna.radiowaves.left.and.right" }
        return "checkmark.shield.fill"
    }

    private var heroSubtitleColor: Color {
        if heroSubtitleIsWarning { return .orange }
        return .blue
    }

    private var heroSubtitleText: String {
        if manager.isStreamActive && !diagManager.isTracing {
            return L("当前正在串流，请先断开 PS Portal 再开始诊断。",
                     "A stream is currently active. Disconnect PS Portal before starting diagnostics.")
        }
        if let msg = diagManager.traceStatusMessage {
            return msg
        }
        return L("仅对已填的 PS5 与 PS Portal IP 做定点只读检查与握手追踪",
                 "Read-only checks and handshake tracing limited to your configured PS5 and PS Portal IPs")
    }

    // MARK: - 左栏上卡：基础环境检查（2×3 网格）

    private var environmentSectionCard: some View {
        let total = diagManager.envItems.count
        let passCount = diagManager.envItems.filter { $0.status == .pass }.count
        let hasFail = diagManager.envItems.contains { $0.status == .fail }
        let hasWarn = diagManager.envItems.contains { $0.status == .warn }
        let summaryTint: Color = hasFail ? .red : (hasWarn ? .orange : (passCount == total && total > 0 ? .green : .secondary))

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(L("基础环境检查", "Environment Check"))
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(theme.primaryText)

                Spacer()

                Text("\(passCount)/\(total) \(L("项通过", "passed"))")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(summaryTint)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3.5)
                    .background(
                        Capsule()
                            .fill(summaryTint.opacity(0.13))
                            .overlay(Capsule().strokeBorder(summaryTint.opacity(0.30), lineWidth: 0.7))
                    )
            }

            LazyVGrid(columns: envColumns, spacing: 8) {
                ForEach(diagManager.envItems) { item in
                    envCell(item)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(theme.studioCardFill)
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(theme.studioCardBorder, lineWidth: 0.8))
        )
    }

    private func envCell(_ item: PortalEnvCheckItem) -> some View {
        let tint = severityColor(item.status)
        return HStack(alignment: .top, spacing: 9) {
            Circle()
                .fill(tint)
                .frame(width: 8, height: 8)
                .padding(.top, 5)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(item.title)
                        .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(theme.primaryText)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Text(item.summary)
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(tint)
                        .lineLimit(1)
                }
                if !item.detail.isEmpty {
                    Text(item.detail)
                        .font(.system(size: 10.5))
                        .foregroundStyle(theme.secondaryText)
                        .lineLimit(1)
                }
            }
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(colorScheme == .dark ? Color.white.opacity(0.05) : Color.black.opacity(0.035))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(tint.opacity(0.24), lineWidth: 0.7))
        )
    }

    // MARK: - 左栏下卡：连接过程诊断

    private var traceSectionCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(L("连接过程诊断", "Handshake Trace"))
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(theme.primaryText)

                Spacer()

                if diagManager.isTracing {
                    Text(L("剩余 \(diagManager.remainingSeconds)s", "\(diagManager.remainingSeconds)s left"))
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(Color.blue)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 3.5)
                        .background(Capsule().fill(Color.blue.opacity(0.12)))
                } else {
                    Text(L("开始后请在 PS Portal 断开并重连 PS5", "Disconnect & reconnect PS5 on Portal after starting"))
                        .font(.system(size: 11))
                        .foregroundStyle(theme.secondaryText.opacity(0.85))
                        .lineLimit(1)
                }
            }

            if diagManager.isTracing {
                let remainingRatio = min(max(Double(diagManager.remainingSeconds) / Double(max(diagManager.totalWindowSeconds, 1)), 0), 1)
                ProgressView(value: remainingRatio)
                    .tint(Color.blue)
                    .animation(.linear(duration: 0.9), value: diagManager.remainingSeconds)
            }

            // 6 步状态格
            HStack(spacing: 8) {
                ForEach(diagManager.traceSteps) { step in
                    stepCell(step)
                }
            }

            if let verdict = diagManager.traceVerdict {
                verdictCard(verdict)
            } else {
                tracePlaceholderCard
            }

            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(theme.studioCardFill)
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(theme.studioCardBorder, lineWidth: 0.8))
        )
    }

    private func stepCell(_ step: PortalDiagStep) -> some View {
        let tint = severityColor(step.status)
        return VStack(spacing: 5) {
            Text(step.title)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(theme.secondaryText)
                .lineLimit(1)
            Text(step.value)
                .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                .foregroundStyle(step.status == .pending ? theme.secondaryText : tint)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, minHeight: 54)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(step.status == .pending
                      ? (colorScheme == .dark ? Color.white.opacity(0.04) : Color.black.opacity(0.03))
                      : tint.opacity(colorScheme == .dark ? 0.14 : 0.10))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(step.status == .pending ? theme.studioCardBorder : tint.opacity(0.45), lineWidth: 0.8)
                )
        )
    }

    private func verdictCard(_ verdict: PortalDiagVerdict) -> some View {
        let tint = severityColor(verdict.severity)
        return VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 8) {
                Image(systemName: verdict.severity == .pass ? "checkmark.circle.fill" : (verdict.severity == .warn ? "exclamationmark.triangle.fill" : "xmark.octagon.fill"))
                    .foregroundStyle(tint)
                Text(verdict.title)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(theme.primaryText)
                Spacer()
                if verdict.suggestSwitchTwoWay && manager.relayMode != .twoWayTelemetry {
                    Button {
                        if !manager.autoWatchEnabled && manager.isRunning {
                            manager.stopRelay()
                        }
                        manager.setRelayMode(.twoWayTelemetry)
                    } label: {
                        Text(L("切换双向验证", "Switch to Two-Way"))
                            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(Color.white)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(Color.blue))
                    }
                    .buttonStyle(.plain)
                    .pointingHandOnHover()
                }
            }
            Text(verdict.detail)
                .font(.system(size: 11.5))
                .foregroundStyle(theme.primaryText.opacity(0.9))
                .fixedSize(horizontal: false, vertical: true)
            Text(verdict.suggestion)
                .font(.system(size: 11.5))
                .foregroundStyle(theme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(tint.opacity(colorScheme == .dark ? 0.13 : 0.09))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(tint.opacity(0.36), lineWidth: 0.8))
        )
    }

    private var tracePlaceholderCard: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Image(systemName: "info.circle.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(Color.blue.opacity(0.85))
                Text(diagManager.isTracing
                     ? L("正在等待 PS Portal 发起连接握手…", "Waiting for PS Portal handshake…")
                     : L("当前模式：\(manager.relayMode.title)", "Current Mode: \(manager.relayMode.title)"))
                    .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(theme.primaryText)
            }
            Text(L("点击右上角「开始诊断」后，请在 PS Portal 上断开并重新连接一次 PS5。引擎会按 6 个阶段实时追踪发现、引导、连接、协商、写入与串流状态。",
                   "Click Start Diagnostics above, then disconnect and reconnect PS5 once on your PS Portal. All 6 handshake stages are tracked in real time."))
                .font(.system(size: 11.5))
                .foregroundStyle(theme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(colorScheme == .dark ? Color.white.opacity(0.04) : Color.black.opacity(0.025))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(theme.studioCardBorder, lineWidth: 0.7))
        )
    }

    // MARK: - 左栏底卡：诊断目标与模式（对齐左下角防休眠卡）

    private var diagnosticsTargetCard: some View {
        let ps5Text = manager.ps5IP.trimmingCharacters(in: .whitespacesAndNewlines)
        let portalText = manager.portalIP.trimmingCharacters(in: .whitespacesAndNewlines)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                HStack(spacing: 8) {
                    HStack(spacing: 5) {
                        Image(systemName: "tv.fill")
                            .font(.system(size: 10.5))
                        Text("PS5 \(ps5Text.isEmpty ? "-" : ps5Text)")
                            .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                            .lineLimit(1)
                    }
                    .foregroundStyle(Color.blue)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(
                        Capsule()
                            .fill(Color.blue.opacity(colorScheme == .dark ? 0.14 : 0.09))
                            .overlay(Capsule().strokeBorder(Color.blue.opacity(0.32), lineWidth: 0.7))
                    )

                    HStack(spacing: 5) {
                        Image(systemName: "gamecontroller.fill")
                            .font(.system(size: 10.5))
                        Text("Portal \(portalText.isEmpty ? "-" : portalText)")
                            .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                            .lineLimit(1)
                    }
                    .foregroundStyle(Color.indigo)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(
                        Capsule()
                            .fill(Color.indigo.opacity(colorScheme == .dark ? 0.14 : 0.09))
                            .overlay(Capsule().strokeBorder(Color.indigo.opacity(0.32), lineWidth: 0.7))
                    )
                }

                Spacer(minLength: 4)

                HStack(spacing: 7) {
                    Text(L("运行模式", "Mode"))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(theme.secondaryText)

                    StudioSegmentedTrack {
                        ForEach(PortalRelayMode.allCases) { mode in
                            StudioSegmentPill(
                                title: mode.shortLabel,
                                isSelected: manager.relayMode == mode,
                                accentColor: .blue,
                                size: .compact,
                                isDisabled: manager.isRunning || diagManager.isTracing
                            ) {
                                manager.setRelayMode(mode)
                            }
                            .help(mode.subtitle)
                        }
                    }
                }
            }

            Divider()
                .opacity(0.2)

            Text(L("诊断日志与导出报告会自动隐藏公网 IP；单向直连若握手超时，可切换双向验证后重试。",
                   "Public IPs are masked automatically in events and reports. Switch to Two-Way if Direct mode times out."))
                .font(.system(size: 11))
                .foregroundStyle(theme.secondaryText.opacity(0.82))
                .lineLimit(1)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(theme.studioCardFill)
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(theme.studioCardBorder, lineWidth: 0.8))
        )
    }

    // MARK: - 右栏卡片：诊断事件与脱敏快照（对齐 liveLogCard）

    private var diagnosticsEventsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "waveform.path.ecg")
                        .font(.system(size: 13))
                        .foregroundStyle(Color.blue)
                    Text(L("诊断事件与脱敏快照", "Diagnostic Events & Snapshot"))
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(theme.primaryText)

                    Text(L("已隐藏公网 IP", "Public IPs Masked"))
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color.green)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2.5)
                        .background(Capsule().fill(Color.green.opacity(0.13)))
                }

                Spacer()

                Button {
                    copyDiagnosticReport()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: copiedNotice ? "checkmark" : "doc.on.doc")
                            .font(.system(size: 11))
                        Text(copiedNotice ? L("已复制", "Copied") : L("复制", "Copy"))
                            .font(.system(size: 11))
                    }
                    .foregroundStyle(copiedNotice ? Color.green : theme.secondaryText)
                }
                .buttonStyle(.plain)
                .pointingHandOnHover()
                .help(L("复制完整脱敏诊断报告", "Copy full masked diagnostic report"))
            }

            diagnosticsConsole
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

    private var diagnosticsConsole: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 5) {
                Text(snapshotHeaderLine)
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(Color.cyan.opacity(0.9))
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)

                Divider()
                    .overlay(Color.white.opacity(0.12))
                    .padding(.vertical, 3)

                if diagManager.recentEvents.isEmpty {
                    Text(L("点击右上角「开始诊断」后，此处将实时显示脱敏后的握手事件流。",
                           "Click Start Diagnostics above to view masked handshake events in real time."))
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(Color.white.opacity(0.55))
                        .padding(.vertical, 8)
                } else {
                    ForEach(Array(diagManager.recentEvents.enumerated()), id: \.offset) { _, rawEvent in
                        let sanitized = PortalDiagSanitizer.sanitize(rawEvent)
                        Text(sanitized)
                            .font(.system(size: 11.5, design: .monospaced))
                            .foregroundStyle(eventColor(for: sanitized))
                            .textSelection(.enabled)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
    }

    private var snapshotHeaderLine: String {
        let ps5 = manager.ps5IP.isEmpty ? "-" : manager.ps5IP
        let portal = manager.portalIP.isEmpty ? "-" : manager.portalIP
        let raw = "IF=\(manager.selectedInterface)  MODE=\(manager.relayMode.rawValue)  RATE=\(manager.targetBitrate.shortTag)  PS5=\(ps5)  PORTAL=\(portal)"
        return PortalDiagSanitizer.sanitize(raw)
    }

    private func copyDiagnosticReport() {
        let report = diagManager.exportSanitizedDiagnosticReport(manager: manager)
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(report, forType: .string)
        copiedNotice = true
        Task {
            try? await Task.sleep(for: .seconds(2))
            copiedNotice = false
        }
    }

    private func eventColor(for line: String) -> Color {
        let lower = line.lowercased()
        if lower.contains("\"error\"") || lower.contains("fail") || lower.contains("mismatch") {
            return Color.red
        }
        if lower.contains("streaming") || lower.contains("direct_released") || lower.contains("\"patched\":1") {
            return Color.green
        }
        if lower.contains("warn") || lower.contains("timeout") || lower.contains("no_data") || lower.contains("ipv6") {
            return Color.yellow
        }
        return Color.white.opacity(0.90)
    }

    private func severityColor(_ severity: PortalDiagSeverity) -> Color {
        switch severity {
        case .pending: return .secondary
        case .active: return .blue
        case .pass: return .green
        case .warn: return .orange
        case .fail: return .red
        }
    }
}
