import Foundation
import Combine

/// 应用界面显示语言（目前支持简体中文与英文）
public enum AppLanguage: String, Sendable {
    case zh = "zh"
    case en = "en"

    public var diagLang: PortalDiagLang {
        self == .zh ? .zh : .en
    }

    public var shortPillLabel: String {
        self == .zh ? "中文" : "EN"
    }
}

/// 用户可配置的语言偏好：跟随系统 / 简体中文 / English
public enum AppLanguagePreference: String, CaseIterable, Identifiable, Sendable {
    case system = "system"
    case zh = "zh"
    case en = "en"

    public var id: String { rawValue }

    public var menuTitle: String {
        switch self {
        case .system: return L("跟随系统", "System")
        case .zh: return "简体中文"
        case .en: return "English"
        }
    }
}

private let kAppLanguagePreferenceKey = "com.rabbit.portal-high-bitrate.language"

/// 线程安全的中英双语文案选择函数（nonisolated 以兼容 Sendable 枚举属性与后台任务）
nonisolated public func L(_ zh: String, _ en: String) -> String {
    AppLanguageManager.currentLanguage() == .zh ? zh : en
}

/// 管理界面语言偏好与系统语言自动探测
@MainActor
public final class AppLanguageManager: ObservableObject {
    public static let shared = AppLanguageManager()

    @Published public var preference: AppLanguagePreference {
        didSet {
            guard preference != oldValue else { return }
            UserDefaults.standard.set(preference.rawValue, forKey: kAppLanguagePreferenceKey)
            let next = Self.resolveLanguage(for: preference)
            if resolvedLanguage != next {
                resolvedLanguage = next
            }
        }
    }

    @Published public private(set) var resolvedLanguage: AppLanguage

    private var localeObserver: NSObjectProtocol?

    private init() {
        let savedRaw = UserDefaults.standard.string(forKey: kAppLanguagePreferenceKey) ?? ""
        let initialPref = AppLanguagePreference(rawValue: savedRaw) ?? .system
        self.preference = initialPref
        self.resolvedLanguage = Self.resolveLanguage(for: initialPref)

        // 跟随系统模式下响应系统区域/语言切换
        localeObserver = NotificationCenter.default.addObserver(
            forName: NSLocale.currentLocaleDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.preference == .system else { return }
                let next = Self.resolveSystemLanguage()
                if self.resolvedLanguage != next {
                    self.resolvedLanguage = next
                }
            }
        }
    }

    nonisolated public static func resolveSystemLanguage() -> AppLanguage {
        let preferred = Locale.preferredLanguages.first ?? Locale.current.identifier
        return preferred.lowercased().hasPrefix("zh") ? .zh : .en
    }

    nonisolated public static func resolveLanguage(for preference: AppLanguagePreference) -> AppLanguage {
        switch preference {
        case .system: return resolveSystemLanguage()
        case .zh: return .zh
        case .en: return .en
        }
    }

    /// 直接读取 UserDefaults（Darwin 上线程安全），避免 Swift 6 下跨 actor 访问 @MainActor 单例
    nonisolated public static func currentLanguage() -> AppLanguage {
        let raw = UserDefaults.standard.string(forKey: kAppLanguagePreferenceKey) ?? ""
        let pref = AppLanguagePreference(rawValue: raw) ?? .system
        return resolveLanguage(for: pref)
    }
}
