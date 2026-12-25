import Foundation
import Combine
import Darwin
import SystemConfiguration

struct PortalEnvCheckItem: Identifiable, Sendable, Equatable {
    let id: String
    let title: String
    let status: PortalDiagSeverity
    let summary: String
    let detail: String
}

private struct ProbePS5Response: Decodable, Sendable {
    let ip: String?
    let ddp_ok: Int?
    let state: String?
    let tcp9295_ok: Int?
    let host_name: String?
    let host_type: String?
    let rtt_ms: Double?
}

@MainActor
final class PortalDiagnosticsManager: ObservableObject {
    static let shared = PortalDiagnosticsManager()

    @Published private(set) var envItems: [PortalEnvCheckItem] = PortalDiagnosticsManager.defaultEnvItems()
    @Published private(set) var isCheckingEnv = false

    @Published private(set) var isTracing = false
    @Published private(set) var remainingSeconds = 60
    @Published private(set) var totalWindowSeconds = 60
    @Published private(set) var traceSteps: [PortalDiagStep] = PortalDiagEvaluator.emptySteps(lang: AppLanguageManager.currentLanguage().diagLang)
    @Published private(set) var traceVerdict: PortalDiagVerdict?
    @Published private(set) var traceStatusMessage: String?
    @Published private(set) var recentEvents: [String] = []

    private var activeFunnel: PortalDiagFunnel?
    private var startedEngineForDiagnostics = false
    private var suspendedAutoWatchForDiagnostics = false
    private var isRestartingForTwoWayDiag = false
    private var relaunchTask: Task<Void, Never>?
    private var traceTimerTask: Task<Void, Never>?
    private var envCheckTask: Task<Void, Never>?
    private var cancellables = Set<AnyCancellable>()
    private var lastTimedOut = false
    private var traceStartedAtEpoch: Int64 = 0

    private static let baseWindowSeconds = 60
    private static let maxWindowSeconds = 80
    private static let maxRecentEvents = 30

    private init() {
        AppLanguageManager.shared.$resolvedLanguage
            .dropFirst()
            .sink { [weak self] newLang in
                guard let self else { return }
                let diagLang = newLang.diagLang
                if let funnel = self.activeFunnel {
                    let eval = PortalDiagEvaluator.evaluate(funnel: funnel, timedOut: self.lastTimedOut, lang: diagLang)
                    self.traceSteps = eval.steps
                    if self.traceVerdict != nil {
                        self.traceVerdict = eval.verdict
                    }
                } else {
                    self.traceSteps = PortalDiagEvaluator.emptySteps(lang: diagLang)
                }
                if !self.isCheckingEnv {
                    if self.envItems.allSatisfy({ $0.status == .pending }) {
                        self.envItems = Self.defaultEnvItems()
                    } else {
                        self.runEnvironmentCheck(manager: PortalRelayManager.shared)
                    }
                }
            }
            .store(in: &cancellables)
    }

    private static func defaultEnvItems() -> [PortalEnvCheckItem] {
        let pending = L("待检查", "Pending")
        return [
            PortalEnvCheckItem(id: "route_topology", title: L("路由与网段拓扑", "Route & Subnet"), status: .pending, summary: pending, detail: ""),
            PortalEnvCheckItem(id: "host_guard", title: L("权限与提权状态", "Privileges & Helper"), status: .pending, summary: pending, detail: ""),
            PortalEnvCheckItem(id: "ps5_probe", title: L("PS5 远程游玩验活", "PS5 Remote Play"), status: .pending, summary: pending, detail: ""),
            PortalEnvCheckItem(id: "portal_mac", title: L("Portal 与 MAC 校验", "Portal & MAC"), status: .pending, summary: pending, detail: ""),
            PortalEnvCheckItem(id: "link_mtu", title: L("网卡链路与 MTU", "Link & MTU"), status: .pending, summary: pending, detail: ""),
            PortalEnvCheckItem(id: "ipv6_warn", title: L("IPv6 双栈预警", "IPv6 Dual-Stack"), status: .pending, summary: pending, detail: "")
        ]
    }

    // MARK: - 上半区：基础环境检查（只读、固定 2×3）

    func runEnvironmentCheck(manager: PortalRelayManager) {
        envCheckTask?.cancel()
        isCheckingEnv = true
        let checkingText = L("检查中…", "Checking…")
        envItems = Self.defaultEnvItems().map {
            PortalEnvCheckItem(id: $0.id, title: $0.title, status: .active, summary: checkingText, detail: "")
        }

        let iface = manager.selectedInterface
        let ps5IP = manager.ps5IP.trimmingCharacters(in: .whitespacesAndNewlines)
        let portalIP = manager.portalIP.trimmingCharacters(in: .whitespacesAndNewlines)
        let savedPS5MAC = manager.ps5MAC.lowercased()
        let savedPortalMAC = manager.portalMAC.lowercased()
        let savedGatewayMAC = manager.homeGatewayMAC.lowercased()
        let enginePath = manager.preferredProbeEnginePath

        envCheckTask = Task.detached(priority: .userInitiated) { [weak self] in
            let routeItem = Self.checkRouteTopology(
                iface: iface,
                ps5IP: ps5IP,
                portalIP: portalIP,
                savedGatewayMAC: savedGatewayMAC
            )
            let guardItem = Self.checkHostGuard(stagedEnginePath: enginePath)
            let ps5Item = Self.checkPS5Probe(ps5IP: ps5IP, iface: iface, enginePath: enginePath)
            var arpSnapshot = PortalRelayManager.collectPortalScanArpSnapshot(
                targetIface: iface,
                activeIfaceNames: iface.isEmpty ? [] : [iface],
                localIP: "",
                gatewayIP: ""
            )
            // macOS 内核不会将 BPF 原始帧收到的 ARP 回复写入系统表；仅对缺失的目标单播 IP 发 1 字节 UDP/9 触发内核解析
            let missingIPs = [ps5IP, portalIP].filter {
                PortalRelayManager.isValidUnicastIPv4($0) && arpSnapshot[$0] == nil
            }
            if !missingIPs.isEmpty {
                Self.nudgeKernelARP(for: missingIPs, interfaceName: iface)
                try? await Task.sleep(for: .milliseconds(250))
                arpSnapshot = PortalRelayManager.collectPortalScanArpSnapshot(
                    targetIface: iface,
                    activeIfaceNames: iface.isEmpty ? [] : [iface],
                    localIP: "",
                    gatewayIP: ""
                )
            }
            let macItem = Self.checkPortalAndPS5MAC(
                ps5IP: ps5IP,
                portalIP: portalIP,
                savedPS5MAC: savedPS5MAC,
                savedPortalMAC: savedPortalMAC,
                arpSnapshot: arpSnapshot
            )
            let mtuItem = Self.checkLinkAndMTU(iface: iface)
            let ipv6Item = Self.checkIPv6Neighbors(
                ps5IP: ps5IP,
                portalIP: portalIP,
                savedPS5MAC: savedPS5MAC,
                savedPortalMAC: savedPortalMAC,
                arpSnapshot: arpSnapshot
            )

            guard !Task.isCancelled else { return }
            let results = [routeItem, guardItem, ps5Item, macItem, mtuItem, ipv6Item]
            await MainActor.run { [weak self] in
                guard let self, !Task.isCancelled else { return }
                self.envItems = results
                self.isCheckingEnv = false
                self.envCheckTask = nil
            }
        }
    }

    // MARK: - 下半区：连接过程诊断

    func startTrace(manager: PortalRelayManager) {
        guard !isTracing else { return }
        if manager.isStreamActive {
            traceStatusMessage = L("当前正在串流，请先断开 PS Portal 再开始诊断。",
                                   "A stream is currently active. Disconnect PS Portal before starting diagnostics.")
            return
        }
        if let cd = manager.cooldownRemainingSeconds, cd > 0 {
            traceStatusMessage = L("引擎处于冷却期（剩余 \(cd)s），请稍候再开始诊断。",
                                   "Engine is cooling down (\(cd)s left). Please wait before starting diagnostics.")
            return
        }
        let ps5 = manager.ps5IP.trimmingCharacters(in: .whitespacesAndNewlines)
        let portal = manager.portalIP.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !ps5.isEmpty, !portal.isEmpty,
              PortalRelayManager.isValidUnicastIPv4(ps5),
              PortalRelayManager.isValidUnicastIPv4(portal),
              ps5 != portal else {
            traceVerdict = PortalDiagVerdict(
                severity: .fail,
                code: "invalid_config",
                title: L("设备 IP 配置不完整", "Incomplete Device IP Config"),
                detail: L("请填写合法且不同的 PS5 IP 与 PS Portal IP。",
                          "Enter valid and distinct PS5 and PS Portal IPv4 addresses."),
                suggestion: L("在主界面补全并保存 IP 后再开始诊断。",
                              "Fill in and save both IPs in the Booster tab, then retry.")
            )
            return
        }
        guard manager.isPS5OnDirectLAN() else {
            traceVerdict = PortalDiagVerdict(
                severity: .fail,
                code: "route_mismatch",
                title: L("目标设备不在当前局域网子网", "Device Not on Selected Subnet"),
                detail: L("所选网卡 \(manager.selectedInterface) 与 PS5 IP \(ps5) 不在同一二层网段。",
                          "Selected interface \(manager.selectedInterface) and PS5 IP \(ps5) are not on the same L2 subnet."),
                suggestion: L("请切换为连接家用局域网的网卡后重试。",
                              "Switch to the interface connected to your home LAN and retry.")
            )
            return
        }

        // 新一轮诊断严禁读取历史状态
        activeFunnel = nil
        lastTimedOut = false
        traceVerdict = nil
        traceStatusMessage = nil
        traceSteps = PortalDiagEvaluator.emptySteps(lang: AppLanguageManager.currentLanguage().diagLang)
        totalWindowSeconds = Self.baseWindowSeconds
        remainingSeconds = Self.baseWindowSeconds
        traceStartedAtEpoch = Int64(Date().timeIntervalSince1970)
        isTracing = true

        relaunchTask?.cancel()
        relaunchTask = nil
        suspendedAutoWatchForDiagnostics = false
        isRestartingForTwoWayDiag = false

        if !manager.isRunning {
            suspendedAutoWatchForDiagnostics = manager.autoWatchEnabled
            startedEngineForDiagnostics = true
            manager.startEngineForDiagnostics()
            if case .error(let msg) = manager.engineState {
                handleEngineError(code: "launch_failed", message: msg, manager: manager)
                return
            }
            if !manager.isRunning {
                handleEngineError(
                    code: "launch_failed",
                    message: manager.lastError ?? L("未能拉起诊断引擎进程，请检查状态后重试。",
                                                    "Failed to start diagnostic engine process. Check status and retry."),
                    manager: manager
                )
                return
            }
        } else if manager.autoWatchEnabled && manager.relayMode == .twoWayTelemetry {
            // 自动监听默认以 oneway 启动，切双向验证诊断需先停旧进程再按 twoway 拉起
            suspendedAutoWatchForDiagnostics = true
            startedEngineForDiagnostics = true
            isRestartingForTwoWayDiag = true
            traceStatusMessage = L("正在切换为双向验证进程以执行诊断…",
                                   "Switching to Two-Way process for diagnostics…")
            manager.stopRelay()
            relaunchTask = Task { @MainActor [weak self, weak manager] in
                guard let self, let manager else { return }
                for _ in 0..<30 {
                    if !manager.isRunning && !manager.isStopping { break }
                    try? await Task.sleep(for: .milliseconds(100))
                    guard !Task.isCancelled, self.isTracing else {
                        self.isRestartingForTwoWayDiag = false
                        return
                    }
                }
                self.isRestartingForTwoWayDiag = false
                self.traceStatusMessage = nil
                guard self.isTracing else { return }
                if manager.isRunning || manager.isStopping {
                    self.handleEngineError(
                        code: "launch_failed",
                        message: L("旧监听进程停止超时，请稍后重试。", "Timed out stopping previous auto-watch process. Please retry."),
                        manager: manager
                    )
                    self.relaunchTask = nil
                    return
                }
                manager.startEngineForDiagnostics()
                if case .error(let msg) = manager.engineState {
                    self.handleEngineError(code: "launch_failed", message: msg, manager: manager)
                } else if !manager.isRunning {
                    self.handleEngineError(
                        code: "launch_failed",
                        message: manager.lastError ?? L("未能拉起双向验证引擎进程。", "Failed to launch Two-Way engine process."),
                        manager: manager
                    )
                }
                self.relaunchTask = nil
            }
        } else {
            startedEngineForDiagnostics = false
        }

        traceTimerTask?.cancel()
        traceTimerTask = Task { @MainActor [weak self, weak manager] in
            while let self, !Task.isCancelled, self.isTracing {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled, self.isTracing else { break }
                if self.remainingSeconds > 1 {
                    self.remainingSeconds -= 1
                } else {
                    self.remainingSeconds = 0
                    if let manager {
                        self.stopTrace(manager: manager, userInitiated: false)
                    } else {
                        self.isTracing = false
                    }
                    break
                }
            }
        }
    }

    func stopTrace(manager: PortalRelayManager, userInitiated: Bool) {
        guard isTracing else { return }
        relaunchTask?.cancel()
        relaunchTask = nil
        isRestartingForTwoWayDiag = false
        traceTimerTask?.cancel()
        traceTimerTask = nil
        isTracing = false

        if !userInitiated {
            lastTimedOut = true
            let eval = PortalDiagEvaluator.evaluate(
                funnel: activeFunnel,
                timedOut: true,
                lang: AppLanguageManager.currentLanguage().diagLang
            )
            traceSteps = eval.steps
            traceVerdict = eval.verdict
        } else {
            traceStatusMessage = L("已手动停止诊断。", "Diagnostics stopped manually.")
        }

        restoreEngineStateAfterTrace(manager: manager, streamSucceeded: false)
    }

    private func restoreEngineStateAfterTrace(manager: PortalRelayManager, streamSucceeded: Bool) {
        let shouldRestoreAutoWatch = suspendedAutoWatchForDiagnostics
        let shouldStopTempEngine = startedEngineForDiagnostics
        suspendedAutoWatchForDiagnostics = false
        startedEngineForDiagnostics = false

        guard !streamSucceeded else { return }
        if shouldStopTempEngine {
            manager.stopRelay()
        }
        if shouldRestoreAutoWatch {
            relaunchTask?.cancel()
            relaunchTask = Task { @MainActor [weak self, weak manager] in
                for _ in 0..<30 {
                    guard let self, let manager, !Task.isCancelled, !self.isTracing else { return }
                    if !manager.isRunning && !manager.isStopping { break }
                    try? await Task.sleep(for: .milliseconds(100))
                }
                guard let self, let manager, !Task.isCancelled, !self.isTracing, manager.autoWatchEnabled else { return }
                self.relaunchTask = nil
                manager.ensureAutoWatchRunning(reason: L("诊断结束恢复自动监听", "Restore auto-watch after diagnostics"))
            }
        }
    }

    func recordEvent(_ rawLine: String) {
        recentEvents.append(rawLine)
        if recentEvents.count > Self.maxRecentEvents {
            recentEvents.removeFirst(recentEvents.count - Self.maxRecentEvents)
        }
    }

    func ingestFunnel(_ funnel: PortalDiagFunnel, rawLine: String, manager: PortalRelayManager) {
        guard isTracing, !isRestartingForTwoWayDiag else { return }
        if funnel.ts > 0 && funnel.ts < traceStartedAtEpoch {
            return
        }
        // 弱触发噪音直接忽略，不产出结论也不结束诊断
        if funnel.weak == 1 && funnel.result == "weak_idle" {
            return
        }

        activeFunnel = funnel
        lastTimedOut = false
        let eval = PortalDiagEvaluator.evaluate(
            funnel: funnel,
            timedOut: false,
            lang: AppLanguageManager.currentLanguage().diagLang
        )
        if eval.ignore { return }
        traceSteps = eval.steps

        // 真实活动续期（剩余 < 20s 时最多顺延至总时长 80s）
        if funnel.hasMeaningfulActivity && remainingSeconds < 20 && totalWindowSeconds < Self.maxWindowSeconds {
            let canAdd = Self.maxWindowSeconds - totalWindowSeconds
            let delta = min(20 - remainingSeconds, canAdd)
            if delta > 0 {
                totalWindowSeconds += delta
                remainingSeconds += delta
            }
        }

        // burst_progress 只刷 6 步格子，不产 verdict、不进 30 条事件环
        if funnel.phase == "burst_progress" {
            return
        }

        recordEvent(rawLine)

        guard let verdict = eval.verdict else { return }
        traceVerdict = verdict
        traceTimerTask?.cancel()
        traceTimerTask = nil
        isTracing = false

        // 停服状态下临时拉起诊断，若成功连上串流绝不停服
        let succeeded = (funnel.result == "streaming" || funnel.result == "direct_released")
        restoreEngineStateAfterTrace(manager: manager, streamSucceeded: succeeded)
        if succeeded,
           !isCheckingEnv,
           envItems.first(where: { $0.id == "portal_mac" })?.status == .warn {
            runEnvironmentCheck(manager: manager)
        }
    }

    func handleEngineError(code: String, message: String, manager: PortalRelayManager) {
        guard isTracing else { return }
        relaunchTask?.cancel()
        relaunchTask = nil
        isRestartingForTwoWayDiag = false
        traceTimerTask?.cancel()
        traceTimerTask = nil
        isTracing = false
        let title: String = {
            switch code {
            case "perm_denied": return L("权限不足，无法启动诊断", "Permission Denied")
            case "mac_conflict": return L("检测到设备 MAC 地址冲突", "MAC Address Conflict Detected")
            default: return L("引擎启动或运行失败", "Engine Launch or Runtime Error")
            }
        }()
        traceVerdict = PortalDiagVerdict(
            severity: .fail,
            code: code,
            title: title,
            detail: message,
            suggestion: code == "perm_denied"
                ? L("请先在主界面点击「启动画质增强」完成管理员权限配置。",
                    "Click Start Booster on the Booster tab to complete administrator setup first.")
                : L("请检查网络配置后重试，或点击「复制诊断信息」排查。",
                    "Check your network settings and retry, or copy diagnostics for troubleshooting.")
        )
        restoreEngineStateAfterTrace(manager: manager, streamSucceeded: false)
    }

    func handleEngineTerminated(exitCode: Int32, manager: PortalRelayManager) {
        guard isTracing, !isRestartingForTwoWayDiag else { return }
        relaunchTask?.cancel()
        relaunchTask = nil
        traceTimerTask?.cancel()
        traceTimerTask = nil
        isTracing = false
        let shouldRestoreAutoWatch = suspendedAutoWatchForDiagnostics
        suspendedAutoWatchForDiagnostics = false
        startedEngineForDiagnostics = false
        if exitCode == 0 {
            lastTimedOut = true
            let eval = PortalDiagEvaluator.evaluate(
                funnel: activeFunnel,
                timedOut: true,
                lang: AppLanguageManager.currentLanguage().diagLang
            )
            traceSteps = eval.steps
            traceVerdict = eval.verdict
        } else {
            let detail = exitCode == 2
                ? L("引擎检测到当前网卡与目标设备不在同一子网（退出码 2）。",
                    "The engine detected a subnet mismatch between the selected interface and target device (exit code 2).")
                : L("引擎进程异常退出（退出码 \(exitCode)）。",
                    "The engine process exited unexpectedly (exit code \(exitCode)).")
            traceVerdict = PortalDiagVerdict(
                severity: .fail,
                code: exitCode == 2 ? "route_mismatch" : "engine_exited",
                title: exitCode == 2 ? L("网段不匹配，诊断已中止", "Subnet Mismatch — Trace Aborted") : L("引擎异常退出，诊断已中止", "Engine Exited — Trace Aborted"),
                detail: detail,
                suggestion: exitCode == 2
                    ? L("请确认所选网卡与 PS5 / Portal 位于同一局域网。",
                        "Ensure the selected interface, PS5, and Portal are on the same LAN.")
                    : L("请检查权限与系统日志后重试，或复制诊断信息。",
                        "Check privileges and logs, then retry or copy diagnostics.")
            )
        }
        if shouldRestoreAutoWatch && exitCode != 2 {
            relaunchTask = Task { @MainActor [weak self, weak manager] in
                try? await Task.sleep(for: .milliseconds(400))
                guard let self, let manager, !Task.isCancelled, !self.isTracing, manager.autoWatchEnabled else { return }
                self.relaunchTask = nil
                manager.ensureAutoWatchRunning(reason: L("诊断结束恢复自动监听", "Restore auto-watch after diagnostics"))
            }
        }
    }

    func clearResultsOnConfigChange() {
        if !isTracing {
            activeFunnel = nil
            lastTimedOut = false
            traceVerdict = nil
            traceStatusMessage = nil
            traceSteps = PortalDiagEvaluator.emptySteps(lang: AppLanguageManager.currentLanguage().diagLang)
        }
    }

    func exportSanitizedDiagnosticReport(manager: PortalRelayManager) -> String {
        var lines: [String] = []
        let now = Date().formatted(date: .numeric, time: .standard)
        lines.append(L("=== Portal High Bitrate 连接诊断报告 ===", "=== Portal High Bitrate Diagnostic Report ==="))
        lines.append("\(L("生成时间", "Generated")): \(now)")
        lines.append("\(L("应用版本", "App Version")): \(AppEnvironmentInfo.fullVersionDisplay)")
        lines.append("\(L("运行模式", "Relay Mode")): \(manager.relayMode.shortLabel) (\(manager.relayMode.rawValue))")
        lines.append("\(L("目标码率", "Target Bitrate")): \(manager.targetBitrate.shortTag)")
        lines.append("\(L("网卡接口", "Interface")): \(manager.selectedInterface)")
        lines.append("PS5 IP/MAC: \(manager.ps5IP) / \(manager.ps5MAC.isEmpty ? "-" : manager.ps5MAC)")
        lines.append("Portal IP/MAC: \(manager.portalIP) / \(manager.portalMAC.isEmpty ? "-" : manager.portalMAC)")
        lines.append("\(L("家庭网关 MAC", "Gateway MAC")): \(manager.homeGatewayMAC.isEmpty ? "-" : manager.homeGatewayMAC)")
        lines.append("")
        lines.append(L("[基础环境检查]", "[Environment Check]"))
        for item in envItems {
            lines.append("- \(item.title): [\(item.status.rawValue)] \(item.summary)")
        }
        lines.append("")
        lines.append(L("[连接过程诊断]", "[Handshake Trace]"))
        for step in traceSteps {
            lines.append("- \(step.title): [\(step.status.rawValue)] \(step.value)")
        }
        if let v = traceVerdict {
            lines.append("\(L("结论", "Verdict")): [\(v.severity.rawValue)] \(v.code) | \(v.title)")
            lines.append("\(L("详情", "Detail")): \(v.detail)")
            lines.append("\(L("建议", "Suggestion")): \(v.suggestion)")
        }
        if !recentEvents.isEmpty {
            lines.append("")
            lines.append("[\(L("最近关键事件", "Recent Key Events")) (\(recentEvents.count))]")
            lines.append(contentsOf: recentEvents)
        }
        let tailLogs = manager.logs.suffix(20)
        if !tailLogs.isEmpty {
            lines.append("")
            lines.append("[\(L("最近日志", "Recent Logs")) (\(tailLogs.count))]")
            lines.append(contentsOf: tailLogs.map(\.text))
        }
        return PortalDiagSanitizer.sanitize(lines.joined(separator: "\n"))
    }

    // MARK: - 6 项只读环境检查实现

    nonisolated private static func checkRouteTopology(
        iface: String,
        ps5IP: String,
        portalIP: String,
        savedGatewayMAC: String
    ) -> PortalEnvCheckItem {
        let title = L("路由与网段拓扑", "Route & Subnet")
        guard !iface.isEmpty, let subnet = ActiveInterfaceInfo.ipv4SubnetInfo(for: iface) else {
            return PortalEnvCheckItem(id: "route_topology", title: title, status: .fail, summary: L("网卡无有效 IPv4", "No Valid IPv4"), detail: L("所选网卡 \(iface) 未获取局域网地址。", "Selected interface \(iface) has no LAN IPv4 address."))
        }
        guard let ps5Addr = ipv4UInt32(ps5IP), let portalAddr = ipv4UInt32(portalIP) else {
            return PortalEnvCheckItem(id: "route_topology", title: title, status: .fail, summary: L("设备 IP 未填写", "Device IP Missing"), detail: L("请先在主界面填写合法的 PS5 与 Portal IP。", "Enter valid PS5 and Portal IPs on the Booster tab first."))
        }
        let ps5Same = (ps5Addr & subnet.mask) == (subnet.ip & subnet.mask)
        let portalSame = (portalAddr & subnet.mask) == (subnet.ip & subnet.mask)
        if !ps5Same || !portalSame {
            return PortalEnvCheckItem(id: "route_topology", title: title, status: .fail, summary: L("不在同一子网", "Different Subnet"), detail: L("请确认 PS5、Portal 与网卡 \(iface) 位于同一二层网段。", "Ensure PS5, Portal, and \(iface) share the same L2 subnet."))
        }
        let (gwIP, _) = ActiveInterfaceInfo.detectGatewayAndInterface()
        let curGwMAC = PortalRelayManager.resolveGatewayMAC(gatewayIP: gwIP, interfaceName: iface)?.lowercased() ?? ""
        if !savedGatewayMAC.isEmpty && !curGwMAC.isEmpty && curGwMAC != savedGatewayMAC {
            return PortalEnvCheckItem(id: "route_topology", title: title, status: .warn, summary: L("网关与已保存不一致", "Gateway Changed"), detail: L("当前网关 \(gwIP)，可能已切换网络环境。", "Current gateway \(gwIP) differs from saved value."))
        }
        return PortalEnvCheckItem(id: "route_topology", title: title, status: .pass, summary: L("\(iface) 同网段正常", "\(iface) Same Subnet"), detail: "\(L("网关", "Gateway")) \(gwIP.isEmpty ? "-" : gwIP)")
    }

    nonisolated private static func checkHostGuard(stagedEnginePath: String) -> PortalEnvCheckItem {
        let title = L("权限与提权状态", "Privileges & Helper")
        let hasSudo = FileManager.default.isExecutableFile(atPath: PortalRelayManager.privilegedEnginePath) &&
            PortalRelayManager.checkPasswordlessSudo()
        if !hasSudo {
            return PortalEnvCheckItem(id: "host_guard", title: title, status: .fail, summary: L("未配置免密提权", "Not Authorized"), detail: L("请返回主界面点击「启动画质增强」完成管理员授权。", "Click Start Booster on the Booster tab to authorize."))
        }
        let synced = PortalRelayManager.isPrivilegedEngineReady(stagedPath: stagedEnginePath)
        if !synced {
            return PortalEnvCheckItem(id: "host_guard", title: title, status: .warn, summary: L("引擎待同步更新", "Helper Update Pending"), detail: L("已授免密权限，下次启动会自动更新特权副本。", "Passwordless sudo ready; helper updates on next launch."))
        }
        return PortalEnvCheckItem(id: "host_guard", title: title, status: .pass, summary: L("BPF 免密就绪", "BPF Helper Ready"), detail: L("可无感读取与转发局域网握手包。", "Ready to capture and relay LAN handshake packets."))
    }

    nonisolated private static func checkPS5Probe(ps5IP: String, iface: String, enginePath: String) -> PortalEnvCheckItem {
        let title = L("PS5 远程游玩验活", "PS5 Remote Play")
        guard PortalRelayManager.isValidUnicastIPv4(ps5IP) else {
            return PortalEnvCheckItem(id: "ps5_probe", title: title, status: .fail, summary: L("PS5 IP 无效", "Invalid PS5 IP"), detail: L("请填写有效的 PS5 IPv4 地址。", "Enter a valid PS5 IPv4 address."))
        }
        if FileManager.default.isExecutableFile(atPath: enginePath) {
            let args = iface.isEmpty ? ["--probe-ps5", ps5IP] : ["--probe-ps5", ps5IP, iface]
            if let out = runQuickStdout(executable: enginePath, arguments: args, timeoutSeconds: 2.0),
               let line = out.split(whereSeparator: \.isNewline).last,
               let data = String(line).data(using: .utf8),
               let resp = try? JSONDecoder().decode(ProbePS5Response.self, from: data) {
                switch resp.state {
                case "standby":
                    return PortalEnvCheckItem(id: "ps5_probe", title: title, status: .pass, summary: L("休眠待机（可唤醒）", "Rest Mode (Wakeable)"), detail: L("休眠态下不探测 TCP/9295。", "TCP/9295 probe skipped while in Rest Mode."))
                case "awake":
                    if resp.tcp9295_ok == 1 {
                        return PortalEnvCheckItem(id: "ps5_probe", title: title, status: .pass, summary: L("开机在线 · 9295 畅通", "Awake · 9295 Open"), detail: resp.host_name ?? "")
                    }
                    return PortalEnvCheckItem(id: "ps5_probe", title: title, status: .warn, summary: L("开机但 9295 不通", "Awake · 9295 Closed"), detail: L("请在 PS5 设置中确认「远程游玩」已开启。", "Verify Remote Play is enabled in PS5 settings."))
                case "invalid_ip":
                    return PortalEnvCheckItem(id: "ps5_probe", title: title, status: .fail, summary: L("PS5 IP 无效", "Invalid PS5 IP"), detail: "")
                default:
                    return PortalEnvCheckItem(id: "ps5_probe", title: title, status: .fail, summary: L("未响应 DDP 探测", "No DDP Response"), detail: L("请检查 PS5 是否开机/待机且 IP 正确。", "Check PS5 power state and configured IP."))
                }
            }
        }
        let ddp = PortalLanDiscovery.probePlayStationDDP(
            targetIPs: [ps5IP],
            broadcastIPs: [],
            interfaceName: iface,
            timeoutMs: 450
        )
        if let hit = ddp[ps5IP] {
            if hit.isStandby {
                return PortalEnvCheckItem(id: "ps5_probe", title: title, status: .pass, summary: L("休眠待机（可唤醒）", "Rest Mode (Wakeable)"), detail: L("已通过 DDP 回退探针确认。", "Confirmed via DDP fallback probe."))
            }
            return PortalEnvCheckItem(id: "ps5_probe", title: title, status: .pass, summary: L("在线（DDP 响应）", "Online (DDP Reply)"), detail: L("已通过 DDP 回退探针确认。", "Confirmed via DDP fallback probe."))
        }
        return PortalEnvCheckItem(id: "ps5_probe", title: title, status: .fail, summary: L("未响应 DDP 探测", "No DDP Response"), detail: L("请检查 PS5 电源与远程游玩设置。", "Check PS5 power and Remote Play settings."))
    }

    nonisolated private static func checkPortalAndPS5MAC(
        ps5IP: String,
        portalIP: String,
        savedPS5MAC: String,
        savedPortalMAC: String,
        arpSnapshot: [String: (ip: String, mac: String, ifName: String)]
    ) -> PortalEnvCheckItem {
        let title = L("Portal 与 MAC 校验", "Portal & MAC")
        if let ps5Entry = arpSnapshot[ps5IP], !savedPS5MAC.isEmpty, ps5Entry.mac.lowercased() != savedPS5MAC {
            return PortalEnvCheckItem(id: "portal_mac", title: title, status: .warn, summary: L("PS5 MAC 与记录不符", "PS5 MAC Mismatch"), detail: L("建议重新核对 PS5 IP。", "Double-check your PS5 IP assignment."))
        }
        guard let portalEntry = arpSnapshot[portalIP] else {
            // Portal 锁屏休眠不回 ARP 属常态，不标 fail
            return PortalEnvCheckItem(id: "portal_mac", title: title, status: .warn, summary: L("Portal 待唤醒验证", "Awaiting Portal Wake"), detail: L("ARP 缓存暂未记录 Portal（休眠常态）。", "Portal not in ARP cache (normal when sleeping)."))
        }
        if !savedPortalMAC.isEmpty && portalEntry.mac.lowercased() != savedPortalMAC {
            return PortalEnvCheckItem(id: "portal_mac", title: title, status: .warn, summary: L("Portal MAC 与记录不符", "Portal MAC Mismatch"), detail: L("建议核对 Portal IP 是否发生变更。", "Check whether Portal IP has changed."))
        }
        return PortalEnvCheckItem(id: "portal_mac", title: title, status: .pass, summary: L("ARP 与 MAC 一致", "ARP & MAC Matched"), detail: L("PS5 与 Portal 均未发现地址冲突。", "No address conflicts detected for PS5 or Portal."))
    }

    nonisolated private static func checkLinkAndMTU(iface: String) -> PortalEnvCheckItem {
        let title = L("网卡链路与 MTU", "Link & MTU")
        guard !iface.isEmpty else {
            return PortalEnvCheckItem(id: "link_mtu", title: title, status: .warn, summary: L("未选择网卡", "No Interface"), detail: "")
        }
        let mtu = readInterfaceMTU(iface)
        let isWiFi = isWiFiInterface(iface)
        if mtu > 0 && mtu < 1500 {
            return PortalEnvCheckItem(id: "link_mtu", title: title, status: .warn, summary: L("MTU \(mtu) 偏低", "Low MTU \(mtu)"), detail: L("可能触发 IP 分片，建议设为 1500。", "May trigger IP fragmentation; 1500 is recommended."))
        }
        if isWiFi {
            return PortalEnvCheckItem(id: "link_mtu", title: title, status: .warn, summary: "Wi-Fi · MTU \(mtu > 0 ? "\(mtu)" : "?")", detail: L("无线中继可能引入抖动，建议接有线或先试 65 Mbps。", "Wi-Fi may add jitter; prefer Ethernet or try 65 Mbps."))
        }
        return PortalEnvCheckItem(id: "link_mtu", title: title, status: .pass, summary: L("有线 · MTU \(mtu > 0 ? "\(mtu)" : "?")", "Ethernet · MTU \(mtu > 0 ? "\(mtu)" : "?")"), detail: L("链路条件良好。", "Link conditions look good."))
    }

    nonisolated private static func checkIPv6Neighbors(
        ps5IP: String,
        portalIP: String,
        savedPS5MAC: String,
        savedPortalMAC: String,
        arpSnapshot: [String: (ip: String, mac: String, ifName: String)]
    ) -> PortalEnvCheckItem {
        let title = L("IPv6 双栈预警", "IPv6 Dual-Stack")
        var targetMACs = Set<String>()
        if !savedPS5MAC.isEmpty { targetMACs.insert(savedPS5MAC) }
        if !savedPortalMAC.isEmpty { targetMACs.insert(savedPortalMAC) }
        if let m = arpSnapshot[ps5IP]?.mac.lowercased(), !m.isEmpty { targetMACs.insert(m) }
        if let m = arpSnapshot[portalIP]?.mac.lowercased(), !m.isEmpty { targetMACs.insert(m) }
        guard !targetMACs.isEmpty else {
            return PortalEnvCheckItem(id: "ipv6_warn", title: title, status: .pass, summary: L("未发现全局 IPv6", "No Global IPv6"), detail: L("暂无可核对的目标设备 MAC。", "No target device MAC available to check."))
        }
        guard let output = runQuickStdout(executable: "/usr/sbin/ndp", arguments: ["-an"], timeoutSeconds: 2.0) else {
            return PortalEnvCheckItem(id: "ipv6_warn", title: title, status: .pass, summary: L("跳过邻居检查", "Check Skipped"), detail: L("未能读取 ndp 表。", "Could not read ndp table."))
        }
        for line in output.split(whereSeparator: \.isNewline) {
            let parts = line.split(whereSeparator: \.isWhitespace).map(String.init)
            guard parts.count >= 2 else { continue }
            let ipToken = parts[0].components(separatedBy: "%").first ?? parts[0]
            guard let macToken = LanOuiDatabase.normalizeMAC(parts[1])?.lowercased(),
                  targetMACs.contains(macToken) else { continue }
            let lowerIP = ipToken.lowercased()
            if !lowerIP.hasPrefix("fe80:") && lowerIP.contains(":") {
                return PortalEnvCheckItem(id: "ipv6_warn", title: title, status: .warn, summary: L("检测到全局 IPv6", "Global IPv6 Found"), detail: L("目标设备存在非 fe80:: 邻居，可能绕过 IPv4 引导。", "Non-link-local IPv6 neighbor found; traffic may bypass IPv4."))
            }
        }
        return PortalEnvCheckItem(id: "ipv6_warn", title: title, status: .pass, summary: L("未发现全局 IPv6", "No Global IPv6"), detail: L("未检测到目标设备的公网/ULA IPv6 邻居。", "No global or ULA IPv6 neighbors found for target devices."))
    }

    // MARK: - 系统工具辅助

    nonisolated private static func nudgeKernelARP(for ips: [String], interfaceName: String) {
        let ifIndex: UInt32 = interfaceName.isEmpty ? 0 : if_nametoindex(interfaceName)
        var byte: UInt8 = 0
        for ip in ips {
            var dst = sockaddr_in()
            dst.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
            dst.sin_family = sa_family_t(AF_INET)
            dst.sin_port = UInt16(9).bigEndian // RFC 863 Discard，不触碰 9295/9296 串流端口
            guard ip.withCString({ inet_pton(AF_INET, $0, &dst.sin_addr) }) == 1 else { continue }
            let sock = socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP)
            guard sock >= 0 else { continue }
            if ifIndex != 0 {
                var idx = ifIndex
                setsockopt(sock, IPPROTO_IP, IP_BOUND_IF, &idx, socklen_t(MemoryLayout<UInt32>.size))
            }
            withUnsafePointer(to: &dst) { ptr in
                ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sa in
                    _ = sendto(sock, &byte, 1, 0, sa, socklen_t(MemoryLayout<sockaddr_in>.size))
                }
            }
            close(sock)
        }
    }

    nonisolated private static func ipv4UInt32(_ ip: String) -> UInt32? {
        var addr = in_addr()
        guard ip.withCString({ inet_pton(AF_INET, $0, &addr) }) == 1 else { return nil }
        return UInt32(bigEndian: addr.s_addr)
    }

    nonisolated private static func readInterfaceMTU(_ iface: String) -> Int {
        let sock = socket(AF_INET, SOCK_DGRAM, 0)
        guard sock >= 0 else { return -1 }
        defer { close(sock) }
        var ifr = ifreq()
        let utf8 = Array(iface.utf8)
        let copyLen = min(utf8.count, Int(IFNAMSIZ) - 1)
        withUnsafeMutableBytes(of: &ifr.ifr_name) { dst in
            for i in 0..<copyLen { dst[i] = utf8[i] }
        }
        let siocGifMtu = UInt(0xC000_0000) | (UInt(MemoryLayout<ifreq>.size & 0x1FFF) << 16) | (UInt(0x69) << 8) | 51
        guard ioctl(sock, siocGifMtu, &ifr) == 0 else { return -1 }
        return Int(ifr.ifr_ifru.ifru_mtu)
    }

    nonisolated private static func isWiFiInterface(_ iface: String) -> Bool {
        if let scList = SCNetworkInterfaceCopyAll() as? [SCNetworkInterface] {
            for item in scList {
                if let bsd = SCNetworkInterfaceGetBSDName(item) as String?, bsd == iface,
                   let type = SCNetworkInterfaceGetInterfaceType(item) as String? {
                    return type == (kSCNetworkInterfaceTypeIEEE80211 as String)
                }
            }
        }
        return false
    }

    nonisolated private static func runQuickStdout(executable: String, arguments: [String], timeoutSeconds: Double) -> String? {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: executable)
        proc.arguments = arguments
        let outPipe = Pipe()
        proc.standardOutput = outPipe
        proc.standardError = FileHandle.nullDevice

        final class DataBox: @unchecked Sendable {
            private let lock = NSLock()
            private var data = Data()
            func append(_ chunk: Data) {
                lock.lock()
                data.append(chunk)
                lock.unlock()
            }
            func snapshot() -> Data {
                lock.lock()
                defer { lock.unlock() }
                return data
            }
        }

        let box = DataBox()
        let sem = DispatchSemaphore(value: 0)
        proc.terminationHandler = { _ in sem.signal() }

        do {
            try proc.run()
        } catch {
            return nil
        }

        let readGroup = DispatchGroup()
        readGroup.enter()
        DispatchQueue.global(qos: .utility).async {
            let handle = outPipe.fileHandleForReading
            while true {
                let chunk = handle.availableData
                if chunk.isEmpty { break }
                box.append(chunk)
            }
            readGroup.leave()
        }

        let waited = sem.wait(timeout: .now() + timeoutSeconds)
        if waited == .timedOut {
            proc.terminate()
            if sem.wait(timeout: .now() + 0.3) == .timedOut {
                kill(proc.processIdentifier, SIGKILL)
            }
            _ = readGroup.wait(timeout: .now() + 0.2)
            return nil
        }
        _ = readGroup.wait(timeout: .now() + 0.5)
        return String(data: box.snapshot(), encoding: .utf8)
    }
}
