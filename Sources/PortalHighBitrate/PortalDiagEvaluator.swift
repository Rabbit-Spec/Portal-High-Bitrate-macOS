import Foundation
import Darwin

public enum PortalDiagLang: String, Sendable {
    case zh
    case en
}

public enum PortalDiagSeverity: String, Sendable, Equatable {
    case pending
    case active
    case pass
    case warn
    case fail
}

/// 精确映射 portal-engine-core v0.2.2 的 diag_funnel 事件载荷（零外部依赖，可跨端复用）
public struct PortalDiagFunnel: Codable, Sendable, Equatable {
    public var ts: Int64
    public var role: String
    public var mode: String
    public var `guard`: String
    public var phase: String
    public var result: String
    public var weak: Int
    public var elapsed: Double
    public var ps5_alive: Int
    public var has_ps5_mac: Int
    public var has_portal_mac: Int
    public var bcast9302: UInt64
    public var arp_who_has: UInt64
    public var arp_reply: UInt64
    public var fwd_out: UInt64
    public var tcp9295: UInt64
    public var tcp9295_syn: UInt64
    public var udp9296: UInt64
    public var udp9296_large: UInt64
    public var patched: UInt64
    public var miss: String
    public var stream_out: UInt64
    public var stream_in: UInt64
    public var ipv6_rp: UInt64
    public var write_err: UInt64
    public var last_errno: Int
    public var trunc_drops: UInt64

    public init(
        ts: Int64 = 0,
        role: String = "bypass",
        mode: String = "direct",
        guard guardStatus: String = "",
        phase: String = "",
        result: String = "",
        weak: Int = 0,
        elapsed: Double = 0,
        ps5_alive: Int = 0,
        has_ps5_mac: Int = 0,
        has_portal_mac: Int = 0,
        bcast9302: UInt64 = 0,
        arp_who_has: UInt64 = 0,
        arp_reply: UInt64 = 0,
        fwd_out: UInt64 = 0,
        tcp9295: UInt64 = 0,
        tcp9295_syn: UInt64 = 0,
        udp9296: UInt64 = 0,
        udp9296_large: UInt64 = 0,
        patched: UInt64 = 0,
        miss: String = "",
        stream_out: UInt64 = 0,
        stream_in: UInt64 = 0,
        ipv6_rp: UInt64 = 0,
        write_err: UInt64 = 0,
        last_errno: Int = 0,
        trunc_drops: UInt64 = 0
    ) {
        self.ts = ts
        self.role = role
        self.mode = mode
        self.`guard` = guardStatus
        self.phase = phase
        self.result = result
        self.weak = weak
        self.elapsed = elapsed
        self.ps5_alive = ps5_alive
        self.has_ps5_mac = has_ps5_mac
        self.has_portal_mac = has_portal_mac
        self.bcast9302 = bcast9302
        self.arp_who_has = arp_who_has
        self.arp_reply = arp_reply
        self.fwd_out = fwd_out
        self.tcp9295 = tcp9295
        self.tcp9295_syn = tcp9295_syn
        self.udp9296 = udp9296
        self.udp9296_large = udp9296_large
        self.patched = patched
        self.miss = miss
        self.stream_out = stream_out
        self.stream_in = stream_in
        self.ipv6_rp = ipv6_rp
        self.write_err = write_err
        self.last_errno = last_errno
        self.trunc_drops = trunc_drops
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.ts = (try? c.decodeIfPresent(Int64.self, forKey: .ts)) ?? 0
        self.role = (try? c.decodeIfPresent(String.self, forKey: .role)) ?? "bypass"
        self.mode = (try? c.decodeIfPresent(String.self, forKey: .mode)) ?? "direct"
        self.`guard` = (try? c.decodeIfPresent(String.self, forKey: .`guard`)) ?? ""
        self.phase = (try? c.decodeIfPresent(String.self, forKey: .phase)) ?? ""
        self.result = (try? c.decodeIfPresent(String.self, forKey: .result)) ?? ""
        self.weak = (try? c.decodeIfPresent(Int.self, forKey: .weak)) ?? 0
        self.elapsed = (try? c.decodeIfPresent(Double.self, forKey: .elapsed)) ?? 0
        self.ps5_alive = (try? c.decodeIfPresent(Int.self, forKey: .ps5_alive)) ?? 0
        self.has_ps5_mac = (try? c.decodeIfPresent(Int.self, forKey: .has_ps5_mac)) ?? 0
        self.has_portal_mac = (try? c.decodeIfPresent(Int.self, forKey: .has_portal_mac)) ?? 0
        self.bcast9302 = (try? c.decodeIfPresent(UInt64.self, forKey: .bcast9302)) ?? 0
        self.arp_who_has = (try? c.decodeIfPresent(UInt64.self, forKey: .arp_who_has)) ?? 0
        self.arp_reply = (try? c.decodeIfPresent(UInt64.self, forKey: .arp_reply)) ?? 0
        self.fwd_out = (try? c.decodeIfPresent(UInt64.self, forKey: .fwd_out)) ?? 0
        self.tcp9295 = (try? c.decodeIfPresent(UInt64.self, forKey: .tcp9295)) ?? 0
        self.tcp9295_syn = (try? c.decodeIfPresent(UInt64.self, forKey: .tcp9295_syn)) ?? 0
        self.udp9296 = (try? c.decodeIfPresent(UInt64.self, forKey: .udp9296)) ?? 0
        self.udp9296_large = (try? c.decodeIfPresent(UInt64.self, forKey: .udp9296_large)) ?? 0
        self.patched = (try? c.decodeIfPresent(UInt64.self, forKey: .patched)) ?? 0
        self.miss = (try? c.decodeIfPresent(String.self, forKey: .miss)) ?? ""
        self.stream_out = (try? c.decodeIfPresent(UInt64.self, forKey: .stream_out)) ?? 0
        self.stream_in = (try? c.decodeIfPresent(UInt64.self, forKey: .stream_in)) ?? 0
        self.ipv6_rp = (try? c.decodeIfPresent(UInt64.self, forKey: .ipv6_rp)) ?? 0
        self.write_err = (try? c.decodeIfPresent(UInt64.self, forKey: .write_err)) ?? 0
        self.last_errno = (try? c.decodeIfPresent(Int.self, forKey: .last_errno)) ?? 0
        self.trunc_drops = (try? c.decodeIfPresent(UInt64.self, forKey: .trunc_drops)) ?? 0
    }

    public var hasMeaningfulActivity: Bool {
        fwd_out > 0 || arp_who_has > 0 || tcp9295 > 0 || udp9296 > 0
    }

    public var isDirectMode: Bool {
        mode == "direct" || mode == "oneway"
    }
}

public struct PortalDiagStep: Identifiable, Sendable, Equatable {
    public let id: String
    public let title: String
    public var value: String
    public var status: PortalDiagSeverity

    public init(id: String, title: String, value: String, status: PortalDiagSeverity) {
        self.id = id
        self.title = title
        self.value = value
        self.status = status
    }
}

public struct PortalDiagVerdict: Sendable, Equatable {
    public let severity: PortalDiagSeverity
    public let code: String
    public let title: String
    public let detail: String
    public let suggestion: String
    public let suggestSwitchTwoWay: Bool

    public init(
        severity: PortalDiagSeverity,
        code: String,
        title: String,
        detail: String,
        suggestion: String,
        suggestSwitchTwoWay: Bool = false
    ) {
        self.severity = severity
        self.code = code
        self.title = title
        self.detail = detail
        self.suggestion = suggestion
        self.suggestSwitchTwoWay = suggestSwitchTwoWay
    }
}

public struct PortalDiagEvaluation: Sendable, Equatable {
    public let ignore: Bool
    public let steps: [PortalDiagStep]
    public let verdict: PortalDiagVerdict?

    public init(ignore: Bool, steps: [PortalDiagStep], verdict: PortalDiagVerdict?) {
        self.ignore = ignore
        self.steps = steps
        self.verdict = verdict
    }
}

public enum PortalDiagEvaluator {
    public static func emptySteps(lang: PortalDiagLang = .zh) -> [PortalDiagStep] {
        if lang == .en {
            return [
                PortalDiagStep(id: "discover", title: "Discover", value: "-", status: .pending),
                PortalDiagStep(id: "redirect", title: "Redirect", value: "-", status: .pending),
                PortalDiagStep(id: "connect", title: "Connect", value: "-", status: .pending),
                PortalDiagStep(id: "negotiate", title: "Negotiate", value: "-", status: .pending),
                PortalDiagStep(id: "patch", title: "Patch", value: "-", status: .pending),
                PortalDiagStep(id: "stream", title: "Stream", value: "-", status: .pending)
            ]
        }
        return [
            PortalDiagStep(id: "discover", title: "发现设备", value: "-", status: .pending),
            PortalDiagStep(id: "redirect", title: "流量引导", value: "-", status: .pending),
            PortalDiagStep(id: "connect", title: "建立连接", value: "-", status: .pending),
            PortalDiagStep(id: "negotiate", title: "码率协商", value: "-", status: .pending),
            PortalDiagStep(id: "patch", title: "写入码率", value: "-", status: .pending),
            PortalDiagStep(id: "stream", title: "开始串流", value: "-", status: .pending)
        ]
    }

    private static func pkts(_ count: UInt64, lang: PortalDiagLang) -> String {
        count == 0 ? "-" : (lang == .en ? "\(count) pkts" : "\(count) 包")
    }

    public static func buildSteps(from f: PortalDiagFunnel, timedOut: Bool, lang: PortalDiagLang = .zh) -> [PortalDiagStep] {
        var steps = emptySteps(lang: lang)

        let discoverCount = f.bcast9302 + f.arp_who_has + f.arp_reply
        let hasDiscover = discoverCount > 0 || f.ps5_alive == 1 || f.has_ps5_mac == 1 || f.fwd_out > 0 || f.tcp9295 > 0 || f.udp9296 > 0
        steps[0].value = discoverCount > 0 ? pkts(discoverCount, lang: lang) : ((f.ps5_alive == 1 || f.has_ps5_mac == 1) ? (lang == .en ? "Ready" : "已就绪") : "-")
        steps[0].status = hasDiscover ? .pass : (timedOut ? .fail : .pending)

        steps[1].value = pkts(f.fwd_out, lang: lang)
        steps[1].status = (f.fwd_out > 0 || f.tcp9295 > 0 || f.udp9296 > 0) ? .pass : .pending

        steps[2].value = pkts(f.tcp9295, lang: lang)
        steps[2].status = (f.tcp9295 > 0 || f.udp9296 > 0) ? .pass : .pending

        steps[3].value = pkts(f.udp9296, lang: lang)
        steps[3].status = (f.udp9296 > 0 || f.patched > 0) ? .pass : .pending

        if f.patched > 0 {
            steps[4].value = lang == .en ? "Patched" : "已写入"
            steps[4].status = .pass
        } else if f.result == "firmware" || f.udp9296_large > 0 {
            steps[4].value = lang == .en ? "Unmatched" : "未匹配"
            steps[4].status = (timedOut || f.phase == "burst_end") ? .fail : .active
        } else {
            steps[4].value = "-"
            steps[4].status = .pending
        }

        if f.result == "streaming" {
            steps[5].value = lang == .en ? "Active" : "已生效"
            steps[5].status = .pass
        } else if f.result == "direct_released" {
            steps[5].value = lang == .en ? "Direct" : "已直连"
            steps[5].status = .pass
        } else if f.phase == "stream_end" {
            steps[5].value = lang == .en ? "Ended" : "已结束"
            steps[5].status = (f.elapsed < 6.0 && (f.isDirectMode ? f.stream_out == 0 : f.stream_in == 0)) ? .fail : .pass
        } else {
            steps[5].value = "-"
            steps[5].status = .pending
        }

        // 若诊断已超时或结束且未成功，将首个卡点步骤标红，避免停在灰色 pending
        let isFailureTerminal = timedOut || f.phase == "preflight_timeout" || (f.phase == "burst_end" && f.result != "streaming" && f.result != "direct_released" && f.result != "already_streaming")
        if isFailureTerminal {
            if let firstPending = steps.firstIndex(where: { $0.status == .pending }) {
                steps[firstPending].status = .fail
            }
        }
        return steps
    }

    public static func evaluate(funnel: PortalDiagFunnel?, timedOut: Bool = false, lang: PortalDiagLang = .zh) -> PortalDiagEvaluation {
        guard let f = funnel else {
            var steps = emptySteps(lang: lang)
            if timedOut {
                steps[0].status = .fail
                let v = PortalDiagVerdict(
                    severity: .fail,
                    code: "no_traffic",
                    title: lang == .en ? "No Portal traffic detected" : "未捕获到 PS Portal 连接流量",
                    detail: lang == .en
                        ? "No discovery or handshake packets were received during the trace window."
                        : "诊断窗口内未收到任何设备发现或握手数据包。",
                    suggestion: lang == .en
                        ? "Verify the selected interface, make sure Mac/PS5/Portal are on the same LAN, and reconnect PS Portal."
                        : "请确认网卡选择正确、Mac / PS5 / Portal 位于同一局域网且未开启 AP 隔离，然后断开并重连一次 PS Portal。"
                )
                return PortalDiagEvaluation(ignore: false, steps: steps, verdict: v)
            }
            return PortalDiagEvaluation(ignore: false, steps: steps, verdict: nil)
        }

        // 1. 过滤弱触发噪音
        if f.weak == 1 && f.result == "weak_idle" {
            return PortalDiagEvaluation(ignore: true, steps: emptySteps(lang: lang), verdict: nil)
        }

        let steps = buildSteps(from: f, timedOut: timedOut, lang: lang)

        // burst_progress 仅刷新 6 步格子，绝不提前生成报错 verdict
        if f.phase == "burst_progress" && !timedOut {
            return PortalDiagEvaluation(ignore: false, steps: steps, verdict: nil)
        }

        // 2. preflight_timeout
        if f.phase == "preflight_timeout" {
            let v = PortalDiagVerdict(
                severity: .fail,
                code: "preflight_timeout",
                title: lang == .en ? "PS5 preflight timed out" : "预检超时，未确认 PS5 在线",
                detail: lang == .en
                    ? "Engine could not confirm PS5 reachability or device MAC address before redirecting traffic."
                    : "引擎未能确认 PS5 在线状态或缺少目标设备的 MAC 地址。",
                suggestion: lang == .en
                    ? "Confirm PS5 is powered on or in Rest Mode with Remote Play enabled, and check the IP addresses."
                    : "请确认 PS5 处于开机或待机（已启用远程游玩）状态，并核对所填 PS5 / Portal IP 是否正确。"
            )
            return PortalDiagEvaluation(ignore: false, steps: steps, verdict: v)
        }

        // 3. P1: mtu_emsgsize（macOS EMSGSIZE=40, Linux EMSGSIZE=90）
        if (f.write_err > 0 && (f.last_errno == Int(EMSGSIZE) || f.last_errno == 90)) || f.trunc_drops > 0 {
            let v = PortalDiagVerdict(
                severity: .fail,
                code: "mtu_emsgsize",
                title: lang == .en ? "Frame send failed (MTU / buffer limit)" : "发送超大帧失败或缓冲截断",
                detail: lang == .en
                    ? "write_err=\(f.write_err), errno=\(f.last_errno), trunc_drops=\(f.trunc_drops)."
                    : "底层网卡写入返回过长错误或接收缓冲发生截断（write_err=\(f.write_err), errno=\(f.last_errno), trunc_drops=\(f.trunc_drops)）。",
                suggestion: lang == .en
                    ? "Disable jumbo frames/offload on the interface and keep MTU at 1500."
                    : "请检查网卡是否开启了巨帧或异常卸载配置，建议将 MTU 保持为 1500。"
            )
            return PortalDiagEvaluation(ignore: false, steps: steps, verdict: v)
        }

        // 4. P2: ipv6_bypass
        if f.ipv6_rp > 0 && f.fwd_out == 0 {
            let v = PortalDiagVerdict(
                severity: .fail,
                code: "ipv6_bypass",
                title: lang == .en ? "IPv6 bypassed the IPv4 engine" : "检测到 IPv6 直连绕过引擎",
                detail: lang == .en
                    ? "Observed \(f.ipv6_rp) IPv6 Remote Play packets while IPv4 forwarding remained 0."
                    : "已捕获 \(f.ipv6_rp) 个 IPv6 串流包，IPv4 引导转发量为 0。",
                suggestion: lang == .en
                    ? "Disable IPv6 on your router LAN or PS5 network settings, then reconnect."
                    : "请在路由器局域网设置或 PS5 网络设置中关闭 IPv6，然后断开重连。"
            )
            return PortalDiagEvaluation(ignore: false, steps: steps, verdict: v)
        }

        // 5. P3: no_traffic（显式 firmware / already_streaming 结论不归入无流量）
        if f.result != "firmware" && f.result != "already_streaming" &&
            f.bcast9302 == 0 && f.arp_who_has == 0 && f.arp_reply == 0 &&
            f.fwd_out == 0 && f.tcp9295 == 0 && f.udp9296 == 0 &&
            f.patched == 0 && f.stream_out == 0 && f.stream_in == 0 {
            let v = PortalDiagVerdict(
                severity: .fail,
                code: "no_traffic",
                title: lang == .en ? "No Portal traffic detected" : "未捕获到 Portal 局域网流量",
                detail: lang == .en
                    ? "No discovery, ARP, or handshake packets from PS Portal were observed."
                    : "未捕获到任何来自 PS Portal 的发现、ARP 或握手数据包。",
                suggestion: lang == .en
                    ? "Check interface selection, AP isolation, VLAN separation, or whether Portal is connecting via PSN cloud relay."
                    : "请检查网卡是否选错、路由器是否开启 AP 隔离 / VLAN 隔离，或 Portal 是否误走了 PSN 云中继。"
            )
            return PortalDiagEvaluation(ignore: false, steps: steps, verdict: v)
        }

        // 6. P4: arp_blocked
        if (f.arp_who_has > 0 || f.arp_reply > 0 || f.bcast9302 > 0) &&
            f.fwd_out == 0 && f.tcp9295 == 0 && f.udp9296 == 0 && f.patched == 0 {
            let v = PortalDiagVerdict(
                severity: .fail,
                code: "arp_blocked",
                title: lang == .en ? "Traffic redirection blocked" : "ARP 流量引导可能被拦截",
                detail: lang == .en
                    ? "Discovery/ARP packets were seen, but no redirected handshake packets passed through the Mac."
                    : "已看到设备发现或 ARP 包，但未捕获到被引导经过 Mac 的握手数据包。",
                suggestion: lang == .en
                    ? "Router ARP protection or client isolation may be dropping redirected frames. Try switching to Two-Way mode."
                    : "路由器或交换机可能开启了 ARP 防护或客户端隔离，可尝试切换为「双向验证」模式后再试。",
                suggestSwitchTwoWay: true
            )
            return PortalDiagEvaluation(ignore: false, steps: steps, verdict: v)
        }

        // 7. P5: auth_or_proxy_blocked
        if f.tcp9295 > 0 && f.udp9296 == 0 {
            let v = PortalDiagVerdict(
                severity: .warn,
                code: "auth_or_proxy_blocked",
                title: lang == .en ? "Control connection reached, UDP handshake missing" : "控制连接已建立，但未进入 UDP/9296 握手",
                detail: lang == .en
                    ? "Observed \(f.tcp9295) TCP/9295 packets without subsequent UDP/9296 traffic."
                    : "已捕获 \(f.tcp9295) 个 TCP/9295 包，但未收到后续 UDP/9296 握手数据。",
                suggestion: lang == .en
                    ? "Check PSN auth status or bypass proxy rules (Surge/Clash Fake-IP/Enhanced mode) for PS5 and PS Portal."
                    : "多为 PSN 鉴权异常或代理软件（Surge / Clash Fake-IP / 增强模式）劫持索尼接口，请对 PS5 与 Portal 放行直连。"
            )
            return PortalDiagEvaluation(ignore: false, steps: steps, verdict: v)
        }

        // 8. P6: launchspec_miss
        if (f.udp9296_large > 0 && f.patched == 0) || f.result == "firmware" {
            let missInfo = f.miss.isEmpty ? "" : " (\(f.miss))"
            let v = PortalDiagVerdict(
                severity: .warn,
                code: "launchspec_miss",
                title: lang == .en ? "Handshake layout not matched" : "握手大包未匹配码率模板",
                detail: lang == .en
                    ? "Captured large UDP/9296 handshake packets, but LaunchSpec could not be patched\(missInfo)."
                    : "已捕获 UDP/9296 握手大包但未成功匹配码率模板\(missInfo)，可能是新固件协议布局变更。",
                suggestion: lang == .en
                    ? "Click Copy Diagnostic Info below and share it for template analysis."
                    : "请点击下方「复制诊断信息」反馈，以便适配新的握手模板。"
            )
            return PortalDiagEvaluation(ignore: false, steps: steps, verdict: v)
        }

        // 9. P7: early_stream_drop / udp_offload
        if f.phase == "stream_end" && f.elapsed < 6.0 {
            let droppedEarly = f.isDirectMode ? (f.stream_out == 0) : (f.stream_in == 0)
            if droppedEarly {
                let v = PortalDiagVerdict(
                    severity: .fail,
                    code: "early_stream_drop",
                    title: lang == .en ? "Stream dropped shortly after start" : "串流启动后过早中断",
                    detail: lang == .en
                        ? String(format: "Session ended after %.1fs without sustained stream packets.", f.elapsed)
                        : String(format: "串流在 %.1f 秒后中断，未检测到持续的媒体数据包。", f.elapsed),
                    suggestion: lang == .en
                        ? "Try switching to Two-Way mode and reconnect PS Portal."
                        : "请尝试切换为「双向验证」模式后重新连接 PS Portal。",
                    suggestSwitchTwoWay: true
                )
                return PortalDiagEvaluation(ignore: false, steps: steps, verdict: v)
            }
        }
        if f.isDirectMode && (timedOut || f.result == "timeout") && f.tcp9295 >= 6 && f.udp9296 > 0 && f.udp9296_large == 0 {
            let v = PortalDiagVerdict(
                severity: .warn,
                code: "udp_offload",
                title: lang == .en ? "Possible router hardware UDP offload" : "疑似路由器硬件流卸载干扰",
                detail: lang == .en
                    ? "Multiple TCP/9295 and small UDP/9296 packets passed, but no large handshake frame was seen."
                    : "控制连接与小包已通过，但未捕获到 UDP/9296 握手大包，可能被路由器硬件直通绕过。",
                suggestion: lang == .en
                    ? "Try switching to Two-Way mode for full handshake interception."
                    : "建议切换为「双向验证」模式后再重新连接。",
                suggestSwitchTwoWay: true
            )
            return PortalDiagEvaluation(ignore: false, steps: steps, verdict: v)
        }

        // 10. P8: ok_enhanced
        if f.patched > 0 && (f.result == "streaming" || f.result == "direct_released" || f.phase == "stream_end") {
            let v = PortalDiagVerdict(
                severity: .pass,
                code: "ok_enhanced",
                title: lang == .en ? "Handshake patched and active" : "全链路正常，码率已成功写入",
                detail: lang == .en
                    ? "Patched \(f.patched) handshake frame(s); stream handoff completed."
                    : "已成功写入 \(f.patched) 次码率参数，握手交接正常完成。",
                suggestion: lang == .en
                    ? "If playback still stutters, wireless bandwidth may be limiting throughput—try 65 Mbps first."
                    : "若画面仍卡顿，多为无线链路带宽瓶颈，建议先将目标码率调至 65 Mbps 测试。"
            )
            return PortalDiagEvaluation(ignore: false, steps: steps, verdict: v)
        }

        // 11. already_streaming
        if f.result == "already_streaming" {
            let v = PortalDiagVerdict(
                severity: .warn,
                code: "already_streaming",
                title: lang == .en ? "Existing stream detected" : "检测到已有正在进行的串流",
                detail: lang == .en
                    ? "Bitrate can only be rewritten during a fresh handshake."
                    : "码率参数仅能在新建握手阶段改写，当前会话无法中途修改。",
                suggestion: lang == .en
                    ? "Disconnect PS Portal and reconnect once to apply the target bitrate."
                    : "请先在 PS Portal 断开当前连接，再重新连接一次即可生效。"
            )
            return PortalDiagEvaluation(ignore: false, steps: steps, verdict: v)
        }

        if timedOut || f.result == "timeout" {
            let v = PortalDiagVerdict(
                severity: .fail,
                code: "timeout",
                title: lang == .en ? "Handshake did not complete in time" : "诊断超时，未完成码率协商",
                detail: lang == .en
                    ? "Partial traffic was observed, but no completed bitrate patch occurred within the window."
                    : "诊断窗口内捕获到了部分网络活动，但未能完成码率写入与串流交接。",
                suggestion: lang == .en
                    ? "Try switching to Two-Way mode or copy the diagnostic info for inspection."
                    : "可尝试切换为「双向验证」模式重试，或点击「复制诊断信息」进一步排查。",
                suggestSwitchTwoWay: true
            )
            return PortalDiagEvaluation(ignore: false, steps: steps, verdict: v)
        }

        return PortalDiagEvaluation(ignore: false, steps: steps, verdict: nil)
    }
}

public enum PortalDiagSanitizer {
    /// 脱敏公网 IPv4 / 公网单播 IPv6，保留私网 IP、CGNAT、链路本地、ULA、回环、MAC 地址与时间戳。
    public static func sanitize(_ input: String) -> String {
        // 先处理 IPv6（含 ::ffff:1.2.3.4），避免点分尾部被 IPv4 正则提前截断成 ::ffff:<PUBLIC_IP>
        var result = replacePublicIPv6(in: input)
        result = replacePublicIPv4(in: result)
        return result
    }

    private static func replacePublicIPv4(in text: String) -> String {
        let pattern = #"(?<![0-9.])(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})(?![0-9.])"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return text }
        let ns = text as NSString
        let matches = regex.matches(in: text, range: NSRange(location: 0, length: ns.length))
        guard !matches.isEmpty else { return text }

        let mutable = NSMutableString(string: text)
        for match in matches.reversed() {
            guard let o1 = Int(ns.substring(with: match.range(at: 1))),
                  let o2 = Int(ns.substring(with: match.range(at: 2))),
                  let o3 = Int(ns.substring(with: match.range(at: 3))),
                  let o4 = Int(ns.substring(with: match.range(at: 4))),
                  (0...255).contains(o1), (0...255).contains(o2),
                  (0...255).contains(o3), (0...255).contains(o4) else {
                continue
            }
            if isPublicIPv4(o1, o2, o3, o4) {
                mutable.replaceCharacters(in: match.range, with: "<PUBLIC_IP>")
            }
        }
        return mutable as String
    }

    private static func isPublicIPv4(_ o1: Int, _ o2: Int, _ o3: Int, _ o4: Int) -> Bool {
        if o1 == 0 && o2 == 0 && o3 == 0 && o4 == 0 { return false }
        if o1 == 255 && o2 == 255 && o3 == 255 && o4 == 255 { return false }
        if o1 == 10 { return false }
        if o1 == 127 { return false }
        if o1 == 169 && o2 == 254 { return false }
        if o1 == 172 && (16...31).contains(o2) { return false }
        if o1 == 192 && o2 == 168 { return false }
        if o1 == 100 && (64...127).contains(o2) { return false }
        if o1 >= 224 { return false } // 组播与保留段
        return true
    }

    private static func replacePublicIPv6(in text: String) -> String {
        // 匹配包含至少两个冒号的 IPv6 候选片段（含 IPv4-mapped 点分尾部）
        let pattern = #"(?<![0-9A-Fa-f:])([0-9A-Fa-f]{0,4}(?::[0-9A-Fa-f]{0,4}){2,7}(?:\.\d{1,3}\.\d{1,3}\.\d{1,3})?)(?![0-9A-Fa-f:.])"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return text }
        let ns = text as NSString
        let matches = regex.matches(in: text, range: NSRange(location: 0, length: ns.length))
        guard !matches.isEmpty else { return text }

        let mutable = NSMutableString(string: text)
        for match in matches.reversed() {
            let candidate = ns.substring(with: match.range)
            // 严格排除 MAC 地址 (6 段 2 位十六进制，不含 ::)
            if isMacAddress(candidate) { continue }
            // 严格排除纯时间戳 (如 12:34:56)
            if isTimestamp(candidate) { continue }
            guard isValidIPv6(candidate) else { continue }
            if isPublicIPv6(candidate) {
                mutable.replaceCharacters(in: match.range, with: "<PUBLIC_IPv6>")
            }
        }
        return mutable as String
    }

    private static func isMacAddress(_ s: String) -> Bool {
        guard !s.contains("::") else { return false }
        let parts = s.split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count == 6 else { return false }
        return parts.allSatisfy { $0.count == 2 && $0.allSatisfy { $0.isHexDigit } }
    }

    private static func isTimestamp(_ s: String) -> Bool {
        let parts = s.split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count == 3 else { return false }
        return parts.allSatisfy { $0.count == 2 && $0.allSatisfy { $0.isNumber } }
    }

    private static func isValidIPv6(_ s: String) -> Bool {
        var addr = in6_addr()
        return s.withCString { inet_pton(AF_INET6, $0, &addr) } == 1
    }

    private static func isPublicIPv6(_ s: String) -> Bool {
        var addr = in6_addr()
        guard s.withCString({ inet_pton(AF_INET6, $0, &addr) }) == 1 else { return false }
        let bytes = withUnsafeBytes(of: &addr) { Array($0) }
        guard bytes.count == 16 else { return false }

        // :: 未指定 / ::1 回环
        if bytes.allSatisfy({ $0 == 0 }) { return false }
        if bytes.prefix(15).allSatisfy({ $0 == 0 }) && bytes[15] == 1 { return false }
        // fe80::/10 链路本地
        if bytes[0] == 0xfe && (bytes[1] & 0xc0) == 0x80 { return false }
        // fc00::/7 ULA 私有
        if (bytes[0] & 0xfe) == 0xfc { return false }
        // ff00::/8 组播
        if bytes[0] == 0xff { return false }
        // ::ffff:0:0/96 IPv4-mapped IPv6：按嵌入的 IPv4 地址判断是否公网
        if bytes[0..<10].allSatisfy({ $0 == 0 }) && bytes[10] == 0xff && bytes[11] == 0xff {
            return isPublicIPv4(Int(bytes[12]), Int(bytes[13]), Int(bytes[14]), Int(bytes[15]))
        }
        // 仅将全球单播 2000::/3 视为公网 IPv6
        return (bytes[0] & 0xe0) == 0x20
    }
}
