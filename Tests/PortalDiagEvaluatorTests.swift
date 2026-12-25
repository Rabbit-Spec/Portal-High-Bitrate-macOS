import Foundation
import Darwin

@main struct PortalDiagEvaluatorTests {
    static func main() {
        // 1. 弱触发噪音过滤
        let weak = PortalDiagFunnel(phase: "burst_end", result: "weak_idle", weak: 1)
        precondition(PortalDiagEvaluator.evaluate(funnel: weak).ignore)

        // 2. burst_progress 不提前产出 verdict
        let progress = PortalDiagFunnel(phase: "burst_progress", bcast9302: 5, fwd_out: 12, tcp9295: 3)
        let pEval = PortalDiagEvaluator.evaluate(funnel: progress)
        precondition(!pEval.ignore && pEval.verdict == nil)
        precondition(pEval.steps[0].value == "5 包" && pEval.steps[1].value == "12 包")

        // 3. preflight_timeout
        let pre = PortalDiagFunnel(phase: "preflight_timeout")
        precondition(PortalDiagEvaluator.evaluate(funnel: pre).verdict?.code == "preflight_timeout")

        // 4. P1 mtu_emsgsize（兼容 macOS EMSGSIZE=40 与 Linux 90）
        let p1Mac = PortalDiagFunnel(phase: "burst_end", write_err: 2, last_errno: Int(EMSGSIZE))
        precondition(PortalDiagEvaluator.evaluate(funnel: p1Mac).verdict?.code == "mtu_emsgsize")
        let p1Linux = PortalDiagFunnel(phase: "burst_end", write_err: 1, last_errno: 90)
        precondition(PortalDiagEvaluator.evaluate(funnel: p1Linux).verdict?.code == "mtu_emsgsize")
        let p1Trunc = PortalDiagFunnel(phase: "burst_end", trunc_drops: 3)
        precondition(PortalDiagEvaluator.evaluate(funnel: p1Trunc).verdict?.code == "mtu_emsgsize")

        // 5. P2 ipv6_bypass
        let p2 = PortalDiagFunnel(phase: "burst_end", ipv6_rp: 8)
        precondition(PortalDiagEvaluator.evaluate(funnel: p2).verdict?.code == "ipv6_bypass")

        // 6. P3 no_traffic
        let p3 = PortalDiagFunnel(phase: "burst_end")
        precondition(PortalDiagEvaluator.evaluate(funnel: p3).verdict?.code == "no_traffic")
        precondition(PortalDiagEvaluator.evaluate(funnel: nil, timedOut: true).verdict?.code == "no_traffic")
        precondition(PortalDiagEvaluator.evaluate(funnel: nil, timedOut: true).steps[0].status == .fail)

        // 7. P4 arp_blocked
        let p4 = PortalDiagFunnel(phase: "burst_end", bcast9302: 13)
        let p4Eval = PortalDiagEvaluator.evaluate(funnel: p4)
        precondition(p4Eval.verdict?.code == "arp_blocked" && p4Eval.verdict?.suggestSwitchTwoWay == true)

        // 8. P5 auth_or_proxy_blocked
        let p5 = PortalDiagFunnel(phase: "burst_end", bcast9302: 4, fwd_out: 10, tcp9295: 6)
        precondition(PortalDiagEvaluator.evaluate(funnel: p5).verdict?.code == "auth_or_proxy_blocked")

        // 9. P6 launchspec_miss
        let p6 = PortalDiagFunnel(phase: "burst_end", tcp9295: 4, udp9296: 10, udp9296_large: 2)
        precondition(PortalDiagEvaluator.evaluate(funnel: p6).verdict?.code == "launchspec_miss")
        let p6Fw = PortalDiagFunnel(phase: "burst_end", result: "firmware")
        precondition(PortalDiagEvaluator.evaluate(funnel: p6Fw).verdict?.code == "launchspec_miss")

        // 10. P7 early_stream_drop（直连只查 stream_out，双向查 stream_in） & udp_offload
        let p7DirectOk = PortalDiagFunnel(mode: "direct", phase: "stream_end", elapsed: 2.0, patched: 1, stream_out: 50, stream_in: 0)
        precondition(PortalDiagEvaluator.evaluate(funnel: p7DirectOk).verdict?.code == "ok_enhanced")
        let p7DirectDrop = PortalDiagFunnel(mode: "direct", phase: "stream_end", elapsed: 2.0, patched: 1, stream_out: 0, stream_in: 0)
        precondition(PortalDiagEvaluator.evaluate(funnel: p7DirectDrop).verdict?.code == "early_stream_drop")
        let p7TwowayDrop = PortalDiagFunnel(mode: "twoway", phase: "stream_end", elapsed: 2.0, patched: 1, stream_out: 50, stream_in: 0)
        precondition(PortalDiagEvaluator.evaluate(funnel: p7TwowayDrop).verdict?.code == "early_stream_drop")
        let p7Offload = PortalDiagFunnel(mode: "direct", phase: "burst_end", result: "timeout", tcp9295: 8, udp9296: 5)
        precondition(PortalDiagEvaluator.evaluate(funnel: p7Offload).verdict?.code == "udp_offload")

        // 11. P8 ok_enhanced & 中文无裸数字 / 无原始 streaming
        let p8 = PortalDiagFunnel(
            mode: "direct",
            phase: "burst_end",
            result: "streaming",
            bcast9302: 13,
            fwd_out: 67,
            tcp9295: 22,
            udp9296: 17,
            patched: 1
        )
        let p8Eval = PortalDiagEvaluator.evaluate(funnel: p8, lang: .zh)
        precondition(p8Eval.verdict?.code == "ok_enhanced")
        precondition(p8Eval.steps.map(\.value) == ["13 包", "67 包", "22 包", "17 包", "已写入", "已生效"])
        precondition(!p8Eval.steps[5].value.contains("streaming"))

        // 12. already_streaming
        let already = PortalDiagFunnel(phase: "burst_end", result: "already_streaming", tcp9295: 2, udp9296: 2)
        precondition(PortalDiagEvaluator.evaluate(funnel: already).verdict?.code == "already_streaming")

        // 13. 双栈脱敏（保留私网/CGNAT/fe80/ULA/::1/MAC/时间戳及 IPv4-mapped 私网）
        let raw = """
        [21:43:59] gw=192.168.50.1 cgnat=100.64.10.2 lan10=10.0.0.5 lan172=172.16.8.1
        pub4=8.8.8.8 pub4b=114.114.114.114 mac=aa:bb:cc:dd:ee:ff
        ll=fe80::1 ula=fd12:3456:789a::1 lo6=::1 pub6=240e:3b1:1234:5678::abcd
        full6=2001:0db8:85a3:0000:0000:8a2e:0370:7334 tail6=240e:940:a03::
        mapPubDot=::ffff:1.2.3.4 mapPubHex=::ffff:0102:0304 mapLan=::ffff:192.168.1.1
        """
        let clean = PortalDiagSanitizer.sanitize(raw)
        precondition(clean.contains("21:43:59"))
        precondition(clean.contains("192.168.50.1"))
        precondition(clean.contains("100.64.10.2"))
        precondition(clean.contains("10.0.0.5"))
        precondition(clean.contains("172.16.8.1"))
        precondition(clean.contains("aa:bb:cc:dd:ee:ff"))
        precondition(clean.contains("fe80::1"))
        precondition(clean.contains("fd12:3456:789a::1"))
        precondition(clean.contains("lo6=::1"))
        precondition(clean.contains("mapLan=::ffff:192.168.1.1"))
        precondition(!clean.contains("8.8.8.8"))
        precondition(!clean.contains("114.114.114.114"))
        precondition(!clean.contains("240e:3b1:1234:5678::abcd"))
        precondition(!clean.contains("2001:0db8:85a3:0000:0000:8a2e:0370:7334"))
        precondition(!clean.contains("240e:940:a03::"))
        precondition(!clean.contains("::ffff:1.2.3.4"))
        precondition(!clean.contains("::ffff:0102:0304"))
        precondition(clean.contains("mapPubDot=<PUBLIC_IPv6>"))
        precondition(clean.contains("mapPubHex=<PUBLIC_IPv6>"))
        precondition(clean.contains("full6=<PUBLIC_IPv6>"))
        precondition(clean.contains("tail6=<PUBLIC_IPv6>"))
        precondition(clean.contains("<PUBLIC_IP>"))
        precondition(clean.contains("<PUBLIC_IPv6>"))

        print("PASS all PortalDiagEvaluator rules, step formatting and dual-stack sanitizer checks")
    }
}
