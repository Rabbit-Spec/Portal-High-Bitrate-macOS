import Foundation

/// IEEE OUI 查询结果
public struct LanOuiMatch: Sendable, Equatable {
    public let prefix: String
    public let shortVendor: String
    public let displayName: String
    public let fullOrg: String
    public let suggestedIcon: String
    public let isLocallyAdministered: Bool
    public let isPrivateOUI: Bool
}

private struct RawOuiEntry: Sendable {
    let shortName: String
    let fullOrg: String
}

/// 离线 IEEE OUI (MA-L / MA-M / MA-S) 查询库
/// 支持 36-bit -> 28-bit -> 24-bit 最长前缀匹配与本地随机私有 MAC 识别（按需懒加载 + 闲置可卸载）
public final class LanOuiDatabase: @unchecked Sendable {
    public static let shared = LanOuiDatabase()

    private let loadLock = NSLock()
    private let lock = NSLock()
    private var isLoaded = false
    private var oui36: [String: RawOuiEntry] = [:]
    private var oui28: [String: RawOuiEntry] = [:]
    private var oui24: [String: RawOuiEntry] = [:]

    public var totalEntryCount: Int {
        ensureLoaded()
        lock.lock()
        let count = oui36.count + oui28.count + oui24.count
        lock.unlock()
        return count
    }

    private init() {}

    /// 释放内存中的 IEEE OUI 查询表（下次打开局域网侦测 / Portal 插件时自动懒加载恢复）
    public func unloadMemoryCache() {
        loadLock.lock()
        lock.lock()
        isLoaded = false
        oui36.removeAll(keepingCapacity: false)
        oui28.removeAll(keepingCapacity: false)
        oui24.removeAll(keepingCapacity: false)
        lock.unlock()
        loadLock.unlock()
    }

    private func ensureLoaded() {
        lock.lock()
        if isLoaded {
            lock.unlock()
            return
        }
        lock.unlock()

        loadLock.lock()
        defer { loadLock.unlock() }

        lock.lock()
        if isLoaded {
            lock.unlock()
            return
        }
        lock.unlock()
        var map36: [String: RawOuiEntry] = [:]
        var map28: [String: RawOuiEntry] = [:]
        var map24: [String: RawOuiEntry] = [:]

        if let url = Self.locateDatabaseFile(),
           let content = try? String(contentsOf: url, encoding: .utf8) {
            map36.reserveCapacity(8000)
            map28.reserveCapacity(7000)
            map24.reserveCapacity(42000)

            content.enumerateLines { line, _ in
                guard !line.isEmpty else { return }
                let parts = line.split(separator: "\t", maxSplits: 2, omittingEmptySubsequences: false)
                guard parts.count >= 2 else { return }
                let prefix = String(parts[0]).lowercased()
                let shortName = String(parts[1]).trimmingCharacters(in: .whitespacesAndNewlines)
                let fullOrg = parts.count >= 3
                    ? String(parts[2]).trimmingCharacters(in: .whitespacesAndNewlines)
                    : shortName

                // Skip IEEE container rows (actual owners are in MA-M / MA-S sub-blocks)
                if fullOrg.caseInsensitiveCompare("IEEE Registration Authority") == .orderedSame {
                    return
                }
                guard !shortName.isEmpty || !fullOrg.isEmpty else { return }

                let entry = RawOuiEntry(
                    shortName: shortName.isEmpty ? fullOrg : shortName,
                    fullOrg: fullOrg.isEmpty ? shortName : fullOrg
                )

                switch prefix.count {
                case 13: // xx:xx:xx:xx:x (36-bit MA-S)
                    map36[prefix] = entry
                case 10: // xx:xx:xx:x (28-bit MA-M)
                    map28[prefix] = entry
                case 8:  // xx:xx:xx (24-bit MA-L)
                    map24[prefix] = entry
                default:
                    break
                }
            }
        }

        // Built-in critical fallback entries in case resource loading fails in unusual launch contexts
        let builtIn24: [String: RawOuiEntry] = [
            "48:9e:9d": RawOuiEntry(shortName: "Gaoshengda", fullOrg: "Hui Zhou Gaoshengda Technology Co.,LTD"),
            "b4:60:ed": RawOuiEntry(shortName: "Xiaomi", fullOrg: "Beijing Xiaomi Mobile Software Co., Ltd"),
            "64:9e:31": RawOuiEntry(shortName: "Xiaomi", fullOrg: "Beijing Xiaomi Mobile Software Co., Ltd"),
            "c8:5c:cc": RawOuiEntry(shortName: "Xiaomi", fullOrg: "Beijing Xiaomi Mobile Software Co., Ltd"),
            "cc:b5:d1": RawOuiEntry(shortName: "Xiaomi", fullOrg: "Beijing Xiaomi Mobile Software Co., Ltd"),
            "dc:ed:83": RawOuiEntry(shortName: "Xiaomi", fullOrg: "Beijing Xiaomi Mobile Software Co., Ltd"),
            "ec:4d:3e": RawOuiEntry(shortName: "Xiaomi", fullOrg: "Beijing Xiaomi Mobile Software Co., Ltd"),
            "24:64:77": RawOuiEntry(shortName: "Xiaomi", fullOrg: "Beijing Xiaomi Mobile Software Co., Ltd"),
            "b8:50:d8": RawOuiEntry(shortName: "Xiaomi", fullOrg: "Beijing Xiaomi Mobile Software Co., Ltd"),
            "e4:fe:43": RawOuiEntry(shortName: "Xiaomi", fullOrg: "Beijing Xiaomi Mobile Software Co., Ltd"),
            "e8:4a:54": RawOuiEntry(shortName: "Xiaomi", fullOrg: "Beijing Xiaomi Mobile Software Co., Ltd"),
            "cc:4d:75": RawOuiEntry(shortName: "Xiaomi", fullOrg: "Beijing Xiaomi Mobile Software Co., Ltd"),
            "7c:c2:94": RawOuiEntry(shortName: "Xiaomi", fullOrg: "Beijing Xiaomi Mobile Software Co., Ltd"),
            "40:31:3c": RawOuiEntry(shortName: "Xiaomi", fullOrg: "XIAOMI Electronics,CO.,LTD"),
            "78:df:72": RawOuiEntry(shortName: "Imilab", fullOrg: "Shanghai Imilab Technology Co.Ltd"),
            "54:ef:44": RawOuiEntry(shortName: "Aqara", fullOrg: "Lumi United Technology Co., Ltd"),
            "6c:80:ab": RawOuiEntry(shortName: "ifanr", fullOrg: "ifanr Inc"),
            "20:37:f0": RawOuiEntry(shortName: "Arcadyan", fullOrg: "Arcadyan Corporation"),
            "48:bc:0e": RawOuiEntry(shortName: "AI-Link", fullOrg: "Sichuan AI-Link Technology Co., Ltd."),
            "84:fc:14": RawOuiEntry(shortName: "Bilian", fullOrg: "SHENZHEN BILIAN ELECTRONIC CO.，LTD"),
            "14:0a:02": RawOuiEntry(shortName: "Bilian", fullOrg: "SHENZHEN BILIAN ELECTRONIC CO.，LTD"),
            "c8:48:05": RawOuiEntry(shortName: "Nintendo", fullOrg: "Nintendo Co.,Ltd"),
            "dc:b4:d9": RawOuiEntry(shortName: "Espressif", fullOrg: "Espressif Inc."),
            "bc:89:c1": RawOuiEntry(shortName: "Apple", fullOrg: "Apple, Inc."),
            "c0:95:6d": RawOuiEntry(shortName: "Apple", fullOrg: "Apple, Inc.")
        ]
        for (prefix, entry) in builtIn24 where map24[prefix] == nil {
            map24[prefix] = entry
        }

        lock.lock()
        self.oui36 = map36
        self.oui28 = map28
        self.oui24 = map24
        self.isLoaded = true
        lock.unlock()
    }

    private static func locateDatabaseFile() -> URL? {
        if let url = Bundle.main.url(forResource: "ieee_oui", withExtension: "tsv"),
           FileManager.default.fileExists(atPath: url.path) {
            return url
        }
        if let resURL = Bundle.main.resourceURL?.appendingPathComponent("ieee_oui.tsv"),
           FileManager.default.fileExists(atPath: resURL.path) {
            return resURL
        }
        let bundleSibling = Bundle.main.bundleURL.appendingPathComponent("Contents/Resources/ieee_oui.tsv")
        if FileManager.default.fileExists(atPath: bundleSibling.path) {
            return bundleSibling
        }
        let sourceRelative = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // PortalHighBitrate
            .deletingLastPathComponent() // Sources
            .deletingLastPathComponent() // Project Root
            .appendingPathComponent("Resources/ieee_oui.tsv")
        if FileManager.default.fileExists(atPath: sourceRelative.path) {
            return sourceRelative
        }
        return nil
    }

    /// 规范化 MAC 地址为小写零填充 xx:xx:xx:xx:xx:xx；若非合法 6 字节 MAC 返回 nil
    public static func normalizeMAC(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        // Handle colon/hyphen separated octets that may omit leading zeros (e.g., e:3f:5:1:2:3 from BSD arp)
        if trimmed.contains(":") || trimmed.contains("-") {
            let sep: Character = trimmed.contains(":") ? ":" : "-"
            let parts = trimmed.split(separator: sep, omittingEmptySubsequences: false)
            if parts.count == 6 {
                var bytes: [String] = []
                bytes.reserveCapacity(6)
                for p in parts {
                    guard !p.isEmpty, p.count <= 2, let val = UInt8(p, radix: 16) else {
                        return nil
                    }
                    bytes.append(String(format: "%02x", val))
                }
                return bytes.joined(separator: ":")
            }
        }

        // Fallback for flat hex or dot-notation (e.g. aabb.ccdd.eeff)
        let hex = trimmed.lowercased().filter { $0.isHexDigit }
        guard hex.count == 12 else { return nil }
        var octets: [String] = []
        var idx = hex.startIndex
        for _ in 0..<6 {
            let nextIdx = hex.index(idx, offsetBy: 2)
            octets.append(String(hex[idx..<nextIdx]))
            idx = nextIdx
        }
        return octets.joined(separator: ":")
    }

    /// 判断 MAC 是否属于本地管理位 (U/L bit = 1) 的随机/私有 MAC
    public static func isLocallyAdministeredMAC(_ rawMac: String) -> Bool {
        guard let norm = normalizeMAC(rawMac),
              let firstByte = UInt8(norm.prefix(2), radix: 16) else {
            return false
        }
        // Ignore multicast bit (0x01) for unicast check; U/L bit is 0x02
        return (firstByte & 0x02) != 0
    }

    /// 按 36-bit -> 28-bit -> 24-bit 顺序查找 IEEE 厂商信息；未命中且 U/L 位为 1 时标注随机私有 MAC
    public func lookup(_ rawMac: String) -> LanOuiMatch? {
        guard let norm = Self.normalizeMAC(rawMac) else { return nil }
        ensureLoaded()
        // Strip colons to easily form 24/28/36-bit keys -> norm format "aa:bb:cc:dd:ee:ff"
        // Length 17 chars:
        // 0..7   = "aa:bb:cc" (8 chars, 24-bit)
        // 0..9   = "aa:bb:cc:d" (10 chars, 28-bit)
        // 0..12  = "aa:bb:cc:dd:e" (13 chars, 36-bit)
        let key36 = String(norm.prefix(13))
        let key28 = String(norm.prefix(10))
        let key24 = String(norm.prefix(8))

        lock.lock()
        let matchEntry: (prefix: String, entry: RawOuiEntry)?
        if let entry = oui36[key36] {
            matchEntry = (key36, entry)
        } else if let entry = oui28[key28] {
            matchEntry = (key28, entry)
        } else if let entry = oui24[key24] {
            matchEntry = (key24, entry)
        } else {
            matchEntry = nil
        }
        lock.unlock()

        if let matchEntry {
            return Self.formatMatch(prefix: matchEntry.prefix, entry: matchEntry.entry)
        }

        if Self.isLocallyAdministeredMAC(norm) {
            return LanOuiMatch(
                prefix: key24,
                shortVendor: L("随机 MAC", "Random MAC"),
                displayName: L("随机私有 MAC", "Random Private MAC"),
                fullOrg: "Locally Administered / Randomized MAC",
                suggestedIcon: "shield.lefthalf.filled",
                isLocallyAdministered: true,
                isPrivateOUI: false
            )
        }

        return nil
    }

    private static func formatMatch(prefix: String, entry: RawOuiEntry) -> LanOuiMatch {
        if entry.fullOrg.caseInsensitiveCompare("Private") == .orderedSame {
            return LanOuiMatch(
                prefix: prefix,
                shortVendor: L("IEEE 隐私", "IEEE Private"),
                displayName: L("隐私注册厂商 (IEEE Private)", "Private Vendor (IEEE Private)"),
                fullOrg: "Private (IEEE Registered)",
                suggestedIcon: "lock.shield",
                isLocallyAdministered: false,
                isPrivateOUI: true
            )
        }

        let lowFull = entry.fullOrg.lowercased()
        let (brandShort, displayName, icon) = mapLocalizedBrand(
            shortName: entry.shortName,
            fullOrg: entry.fullOrg,
            lowFull: lowFull
        )

        return LanOuiMatch(
            prefix: prefix,
            shortVendor: brandShort,
            displayName: displayName,
            fullOrg: entry.fullOrg,
            suggestedIcon: icon,
            isLocallyAdministered: false,
            isPrivateOUI: false
        )
    }

    private static func mapLocalizedBrand(
        shortName: String,
        fullOrg: String,
        lowFull: String
    ) -> (short: String, display: String, icon: String) {
        if lowFull.contains("xiaomi") || shortName == "Xiaomi" {
            return ("Xiaomi", L("Xiaomi (小米)", "Xiaomi"), "sensor.tag.radiowaves.forward")
        }
        if lowFull.contains("zhangyue") || lowFull.contains("ireader") || shortName == "Shenzhen Zhangyue" || shortName == "iReader" {
            return ("iReader", L("iReader (掌阅)", "iReader"), "book.fill")
        }
        if lowFull.contains("lumi united") || lowFull.contains("aqara") || shortName == "Aqara" {
            return ("Aqara", L("Aqara (绿米)", "Aqara"), "lightbulb.led.fill")
        }
        if lowFull.contains("imilab") || shortName.lowercased().contains("imilab") {
            return ("Imilab", L("Imilab (创米科技)", "Imilab"), "video.fill")
        }
        if lowFull.contains("gaoshengda") || shortName == "Gaoshengda" {
            return ("Gaoshengda", L("Gaoshengda (高盛达模组)", "Gaoshengda Module"), "cpu")
        }
        if lowFull.contains("ai-link") || shortName == "AI-Link" {
            return ("AI-Link", L("AI-Link (爱联模组)", "AI-Link Module"), "cpu")
        }
        if lowFull.contains("bilian") || lowFull.contains("b-link") || shortName == "Bilian" {
            return ("Bilian", L("Bilian (必联模组)", "Bilian Module"), "wifi")
        }
        if lowFull.contains("ifanr") || shortName == "ifanr" {
            return ("ifanr", L("ifanr (制糖工厂)", "ifanr"), "bolt.fill")
        }
        if lowFull.contains("arcadyan") || shortName == "Arcadyan" {
            return ("Arcadyan", L("Arcadyan (智易科技)", "Arcadyan"), "tv")
        }
        if lowFull.contains("espressif") || shortName == "Espressif" {
            return ("Espressif", L("Espressif (乐鑫模组)", "Espressif Module"), "cpu")
        }
        if lowFull.contains("tuya") || shortName == "Tuya" {
            return ("Tuya", L("Tuya (涂鸦智能)", "Tuya Smart"), "sensor.tag.radiowaves.forward")
        }
        if lowFull.contains("yeelink") || shortName == "Yeelight" {
            return ("Yeelight", L("Yeelight (易来照明)", "Yeelight"), "lightbulb.fill")
        }
        if lowFull.contains("roborock") || shortName == "Roborock" {
            return ("Roborock", L("Roborock (石头科技)", "Roborock"), "fan.fill")
        }
        if lowFull.contains("dreame") || shortName == "Dreame" {
            return ("Dreame", L("Dreame (追觅)", "Dreame"), "fan.fill")
        }
        if lowFull.contains("ecovacs") || shortName == "Ecovacs" {
            return ("Ecovacs", L("Ecovacs (科沃斯)", "Ecovacs"), "fan.fill")
        }
        if lowFull.contains("apple") || shortName == "Apple" {
            return ("Apple", L("Apple 设备", "Apple Device"), "apple.logo")
        }
        if lowFull.contains("nintendo") || shortName == "Nintendo" {
            return ("Nintendo", L("Nintendo 设备", "Nintendo Device"), "gamecontroller.fill")
        }
        if lowFull.contains("sony") || shortName == "Sony" {
            return ("Sony", L("Sony 设备", "Sony Device"), "gamecontroller.fill")
        }
        if lowFull.contains("huawei") || shortName == "Huawei" {
            return ("Huawei", L("Huawei (华为)", "Huawei"), "iphone")
        }
        if lowFull.contains("honor device") || shortName == "Honor" {
            return ("Honor", L("Honor (荣耀)", "Honor"), "iphone")
        }
        if lowFull.contains("asustek") || shortName == "ASUS" {
            return ("ASUS", L("ASUS (华硕)", "ASUS"), "desktopcomputer")
        }
        if lowFull.contains("tp-link") || shortName == "TP-Link" {
            return ("TP-Link", L("TP-Link (普联)", "TP-Link"), "wifi.router")
        }
        if lowFull.contains("synology") || shortName == "Synology" {
            return ("Synology", L("Synology (群晖)", "Synology"), "externaldrive.connected.to.line.below")
        }
        if lowFull.contains("qnap") || shortName == "QNAP" {
            return ("QNAP", L("QNAP (威联通)", "QNAP"), "externaldrive.connected.to.line.below")
        }
        if lowFull.contains("ubiquiti") || shortName == "Ubiquiti" {
            return ("Ubiquiti", L("Ubiquiti 设备", "Ubiquiti Device"), "wifi.router")
        }
        if lowFull.contains("hikvision") || shortName == "Hikvision" {
            return ("Hikvision", L("Hikvision (海康威视)", "Hikvision"), "video.fill")
        }
        if lowFull.contains("ezviz") || shortName == "EZVIZ" {
            return ("EZVIZ", L("EZVIZ (萤石)", "EZVIZ"), "video.fill")
        }
        if lowFull.contains("dahua") || shortName == "Dahua" {
            return ("Dahua", L("Dahua (大华)", "Dahua"), "video.fill")
        }
        if lowFull.contains("sonos") || shortName == "Sonos" {
            return ("Sonos", L("Sonos 音响", "Sonos Speaker"), "hifispeaker.fill")
        }
        if lowFull.contains("lg electronics") || shortName == "LG" {
            return ("LG", "LG Electronics", "tv")
        }
        if lowFull.contains("samsung") || shortName == "Samsung" {
            return ("Samsung", L("Samsung (三星)", "Samsung"), "display")
        }
        if lowFull.contains("google") || shortName == "Google" {
            return ("Google", L("Google 设备", "Google Device"), "homepod.mini.fill")
        }
        if lowFull.contains("amazon") || shortName == "Amazon" {
            return ("Amazon", L("Amazon 设备", "Amazon Device"), "dot.radiowaves.left.and.right")
        }
        if lowFull.contains("microsoft") || shortName == "Microsoft" {
            return ("Microsoft", L("Microsoft 设备", "Microsoft Device"), "desktopcomputer")
        }
        if lowFull.contains("intel") || shortName == "Intel" {
            return ("Intel", L("Intel 网卡终端", "Intel NIC"), "desktopcomputer")
        }
        if lowFull.contains("realtek") || shortName == "Realtek" {
            return ("Realtek", L("Realtek 网卡终端", "Realtek NIC"), "desktopcomputer")
        }
        if lowFull.contains("broadcom") || shortName == "Broadcom" {
            return ("Broadcom", L("Broadcom 网卡终端", "Broadcom NIC"), "wifi")
        }
        if lowFull.contains("qualcomm") || shortName == "Qualcomm" {
            return ("Qualcomm", L("Qualcomm 无线终端", "Qualcomm Wi-Fi"), "wifi")
        }
        if lowFull.contains("mediatek") || shortName == "MediaTek" {
            return ("MediaTek", L("MediaTek 无线终端", "MediaTek Wi-Fi"), "wifi")
        }
        if lowFull.contains("lenovo") || shortName == "Lenovo" {
            return ("Lenovo", L("Lenovo (联想)", "Lenovo"), "laptopcomputer")
        }
        if lowFull.contains("dell") || shortName == "Dell" {
            return ("Dell", L("Dell (戴尔)", "Dell"), "desktopcomputer")
        }
        if lowFull.contains("hewlett packard") || lowFull.contains("hp inc") || shortName == "HP" {
            return ("HP", L("HP (惠普)", "HP"), "printer.fill")
        }
        if lowFull.contains("raspberry pi") || shortName == "Raspberry Pi" {
            return ("Raspberry Pi", "Raspberry Pi", "cpu")
        }
        if lowFull.contains("gl.inet") || lowFull.contains("gl technologies") || shortName == "GL.iNet" {
            return ("GL.iNet", L("GL.iNet 路由器", "GL.iNet Router"), "wifi.router")
        }
        if lowFull.contains("hisense") {
            return ("Hisense", L("Hisense (海信)", "Hisense"), "tv")
        }
        if lowFull.contains("midea") {
            return ("Midea", L("Midea (美的)", "Midea"), "sensor.tag.radiowaves.forward")
        }
        if lowFull.contains("haier") {
            return ("Haier", L("Haier (海尔)", "Haier"), "sensor.tag.radiowaves.forward")
        }
        if lowFull.contains("gree electric") {
            return ("Gree", L("Gree (格力)", "Gree"), "sensor.tag.radiowaves.forward")
        }
        if lowFull.contains("vivo mobile") {
            return ("vivo", L("vivo 终端", "vivo Device"), "iphone")
        }
        if lowFull.contains("guangdong oppo") || lowFull.contains("oppo") {
            return ("OPPO", L("OPPO 终端", "OPPO Device"), "iphone")
        }
        if lowFull.contains("oneplus") {
            return ("OnePlus", L("OnePlus (一加)", "OnePlus"), "iphone")
        }
        if lowFull.contains("brother industries") {
            return ("Brother", L("Brother 打印机", "Brother Printer"), "printer.fill")
        }
        if lowFull.contains("epson") {
            return ("Epson", L("Epson 打印机", "Epson Printer"), "printer.fill")
        }
        if lowFull.contains("canon") {
            return ("Canon", L("Canon 设备", "Canon Device"), "printer.fill")
        }
        if lowFull.contains("philips") || lowFull.contains("signify") {
            return ("Signify", "Signify / Hue", "lightbulb.fill")
        }
        if lowFull.contains("mercurys") || lowFull.contains("mercury communication") {
            return ("Mercury", L("Mercury (水星网络)", "Mercury"), "wifi.router")
        }
        if lowFull.contains("tenda") {
            return ("Tenda", L("Tenda (腾达)", "Tenda"), "wifi.router")
        }
        if lowFull.contains("h3c") {
            return ("H3C", L("H3C (新华三)", "H3C"), "network")
        }
        if lowFull.contains("ruijie") {
            return ("Ruijie", L("Ruijie (锐捷)", "Ruijie"), "wifi.router")
        }
        if lowFull.contains("zte") {
            return ("ZTE", L("ZTE (中兴)", "ZTE"), "wifi.router")
        }
        if lowFull.contains("netgear") {
            return ("NETGEAR", L("NETGEAR (网件)", "NETGEAR"), "wifi.router")
        }
        if lowFull.contains("mikrotik") {
            return ("MikroTik", L("MikroTik 路由", "MikroTik Router"), "network")
        }
        if lowFull.contains("dyson") {
            return ("Dyson", L("Dyson (戴森)", "Dyson"), "fan.fill")
        }
        if lowFull.contains("bose") {
            return ("Bose", L("Bose 音响", "Bose Speaker"), "hifispeaker.fill")
        }

        let display = fullOrg.count <= 32 ? fullOrg : L("\(shortName) 终端", "\(shortName) Device")
        return (shortName, display, "network")
    }
}
