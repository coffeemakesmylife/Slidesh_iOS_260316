//
//  LanguageManager.swift
//  Slidesh
//
//  App 内语言切换：通过替换 Bundle.main 的类，让现有的 NSLocalizedString
//  直接路由到用户选定语言的 .lproj，无需改动各处调用点。
//  切换后重建根界面即时生效。
//

import UIKit
import ObjectiveC

/// 支持的语言（rawValue = .lproj 目录名）
enum AppLanguage: String, CaseIterable {
    case system                       // 声明顺序即选择列表顺序
    case zhHans = "zh-Hans"
    case en
    case ar
    case es
    case ru
    case de

    /// 对应的 .lproj 资源名；跟随系统时为 nil
    var resourceCode: String? { self == .system ? nil : rawValue }

    /// 选择列表里的展示名（各语言用其母语名）
    var displayName: String {
        switch self {
        case .system: return NSLocalizedString("跟随系统", comment: "")
        case .zhHans: return "中文（简体）"
        case .en:     return "English"
        case .ar:     return "العربية"
        case .es:     return "Español"
        case .ru:     return "Русский"
        case .de:     return "Deutsch"
        }
    }

    /// 是否从右到左（阿拉伯语）
    var isRTL: Bool { self == .ar }

    /// 用于接口 language 参数；跟随系统时返回 nil（由调用处按系统语言推断）
    var apiCode: String? {
        switch self {
        case .system: return nil
        case .zhHans: return "zh"
        default:      return rawValue   // en / ar / es / ru / de
        }
    }
}

final class LanguageManager {

    static let shared = LanguageManager()

    private let storageKey            = "sl_app_language"
    /// 用户在参数设置中手动选择的 PPT 生成语言（API code，如 "ru" / "en" / "zh"）
    private let pptLanguageStorageKey = "sl_ppt_generation_language"
    /// 旧版本直接写 AppleLanguages，升级时迁移一次
    private let legacyKey             = "AppleLanguages"

    private init() {}

    /// 当前语言（未设置则跟随系统）
    var current: AppLanguage {
        UserDefaults.standard.string(forKey: storageKey).flatMap(AppLanguage.init(rawValue:)) ?? .system
    }

    /// 实际生效的 .lproj 语言（跟随系统时按系统偏好在支持列表里挑一个，挑不到用英文）
    var effective: AppLanguage {
        if current != .system { return current }
        for pref in Locale.preferredLanguages {
            if pref.hasPrefix("zh") { return .zhHans }
            if let matched = AppLanguage.allCases.first(where: { $0 != .system && pref.hasPrefix($0.rawValue) }) {
                return matched
            }
        }
        return .en
    }

    /// 供接口使用的 language 参数（选定语言优先，跟随系统则按系统推断）
    var apiLanguageCode: String { effective.apiCode ?? "en" }

    /// 根据当前 App 语言 / 系统偏好推断默认的 PPT 生成语言码（支持全部 12 种生成语言）
    func defaultPPTLanguageCode(
        supportedCodes: [String],
        preferredLanguages: [String] = Locale.preferredLanguages
    ) -> String {
        // 1. 若用户手动指定了 App 语言，优先采用该语言对应的 API 码
        if current != .system, let code = current.apiCode, supportedCodes.contains(code) {
            return code
        }

        // 2. 跟随系统时按系统首选语言列表精确匹配（含繁体中文区分与日/韩/法/意/葡等语言）
        for pref in preferredLanguages {
            let normalized = pref.lowercased()
            if normalized.hasPrefix("zh") {
                let isTraditional = normalized.contains("hant")
                    || normalized.contains("-tw")
                    || normalized.contains("-hk")
                    || normalized.contains("-mo")
                let zhCode = isTraditional ? "zh-Hant" : "zh"
                if supportedCodes.contains(zhCode) { return zhCode }
            }
            let base = normalized.split(whereSeparator: { $0 == "-" || $0 == "_" }).first.map(String.init) ?? normalized
            if let matched = supportedCodes.first(where: { $0.lowercased() == base }) {
                return matched
            }
        }

        // 3. 未命中支持列表时兜底英文，避免海外用户默认落回中文
        return supportedCodes.contains("en") ? "en" : (supportedCodes.first ?? "en")
    }

    /// 读取新建页应使用的 PPT 生成语言：优先使用用户上次手动选择，否则自动跟随 App/系统语言
    func preferredPPTLanguageCode(supportedCodes: [String]) -> String {
        if let saved = UserDefaults.standard.string(forKey: pptLanguageStorageKey),
           supportedCodes.contains(saved) {
            return saved
        }
        return defaultPPTLanguageCode(supportedCodes: supportedCodes)
    }

    /// 持久化用户在参数设置中选择的 PPT 生成语言
    func savePreferredPPTLanguageCode(_ code: String) {
        UserDefaults.standard.set(code, forKey: pptLanguageStorageKey)
    }

    /// 启动时应用当前语言（需在构建 UI 之前调用）
    func applyLanguage() {
        migrateLegacySettingIfNeeded()
        Bundle.setLanguage(current.resourceCode)
        applyLayoutDirection()
    }

    /// 切换语言：持久化 + 同步重置 PPT 默认语言 + 生效 + 重建根界面
    func setLanguage(_ language: AppLanguage) {
        guard language != current else { return }
        if language == .system {
            UserDefaults.standard.removeObject(forKey: storageKey)
        } else {
            UserDefaults.standard.set(language.rawValue, forKey: storageKey)
        }
        // 切换 App 语言后清除历史 PPT 语言偏好，让新建页默认语言立即跟随新语言
        UserDefaults.standard.removeObject(forKey: pptLanguageStorageKey)
        Bundle.setLanguage(current.resourceCode)
        applyLayoutDirection()
        rebuildRootInterface()
    }

    /// 把旧版写入的 AppleLanguages 迁移到自有 key，并清除旧写入避免与系统语言冲突
    private func migrateLegacySettingIfNeeded() {
        guard UserDefaults.standard.string(forKey: storageKey) == nil,
              let domain = Bundle.main.bundleIdentifier,
              // 必须查 app 自身的 persistentDomain：直接读 AppleLanguages 会拿到系统偏好而非用户设置
              let stored = UserDefaults.standard.persistentDomain(forName: domain)?[legacyKey] as? [String],
              let code = stored.first
        else { return }

        if let matched = AppLanguage.allCases.first(where: { $0 != .system && code.hasPrefix($0.rawValue) }) {
            UserDefaults.standard.set(matched.rawValue, forKey: storageKey)
        }
        UserDefaults.standard.removeObject(forKey: legacyKey)
    }

    /// 阿拉伯语强制从右到左，其余从左到右
    private func applyLayoutDirection() {
        let attribute: UISemanticContentAttribute = effective.isRTL ? .forceRightToLeft : .forceLeftToRight
        UIView.appearance().semanticContentAttribute = attribute
    }

    /// 重建根界面使切换即时生效（保留当前所选 Tab）
    private func rebuildRootInterface() {
        guard let window = UIApplication.shared.activeKeyWindow else { return }
        let keepIndex = (window.rootViewController as? CustomTabBarController)?.currentTabIndex ?? 0

        let root = CustomTabBarController()
        root.loadViewIfNeeded()
        root.selectTab(at: keepIndex)
        window.setRootViewControllerSmoothly(root, duration: 0.25)
    }
}

// MARK: - Bundle 语言路由

private var languageBundleKey: UInt8 = 0

/// 替换后的 Bundle 子类：本地化查询改走选定语言的 bundle
private final class AnyLanguageBundle: Bundle {
    override func localizedString(forKey key: String, value: String?, table tableName: String?) -> String {
        guard let bundle = objc_getAssociatedObject(self, &languageBundleKey) as? Bundle else {
            return super.localizedString(forKey: key, value: value, table: tableName)
        }
        return bundle.localizedString(forKey: key, value: value, table: tableName)
    }
}

extension Bundle {
    /// 让 Bundle.main 走自定义子类，从而把 NSLocalizedString 路由到指定语言的 .lproj
    /// - Parameter languageCode: .lproj 资源名；为 nil 时恢复系统默认
    static func setLanguage(_ languageCode: String?) {
        object_setClass(Bundle.main, AnyLanguageBundle.self)
        let targetBundle = languageCode
            .flatMap { Bundle.main.path(forResource: $0, ofType: "lproj") }
            .flatMap(Bundle.init(path:))
        objc_setAssociatedObject(Bundle.main, &languageBundleKey, targetBundle, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
    }
}
