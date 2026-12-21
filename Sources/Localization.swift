import Foundation

// 語言與設定。語言選擇的做法沿用 FolderJump（同一位作者的 MIT 專案）。

enum Prefs {
    static let defaults = UserDefaults.standard

    /// 介面語言代碼；空字串 = 跟隨系統
    static var language: String {
        get { defaults.string(forKey: "language") ?? "" }
        set { defaults.set(newValue, forKey: "language") }
    }
    /// 自動檢查間隔（小時），0 = 不自動檢查
    static var checkIntervalHours: Int {
        defaults.object(forKey: "checkIntervalHours") == nil ? 6 : defaults.integer(forKey: "checkIntervalHours")
    }
    static var checkAtLaunch: Bool {
        defaults.object(forKey: "checkAtLaunch") == nil ? true : defaults.bool(forKey: "checkAtLaunch")
    }
    /// 在清單和選單列狀態裡隱藏的來源
    static var hiddenSources: Set<Source> {
        Set((defaults.string(forKey: "hiddenSources") ?? "").split(separator: ",").compactMap { Source(rawValue: String($0)) })
    }
}

enum Localization {
    /// Resources 裡附的語言，用各自的語言顯示名稱
    static let languages: [(code: String, name: String)] = [
        ("en", "English"), ("zh-Hant", "繁體中文"), ("zh-Hans", "简体中文"), ("ja", "日本語"),
        ("ko", "한국어"), ("th", "ไทย"), ("fil", "Filipino"), ("vi", "Tiếng Việt"),
        ("id", "Bahasa Indonesia"), ("de", "Deutsch"), ("fr", "Français"), ("it", "Italiano"),
        ("es", "Español"), ("pt", "Português"), ("ru", "Русский"), ("hi", "हिन्दी"),
        ("ar", "العربية"), ("he", "עברית"), ("fa", "فارسی"), ("tr", "Türkçe"),
    ]

    nonisolated(unsafe) private(set) static var bundle: Bundle = .main

    /// 依照設定選擇翻譯檔。同時寫入 AppleLanguages，下次啟動時系統元件（例如由右到左的版面）也會用同一種語言。
    static func apply() {
        let code = Prefs.language
        if !code.isEmpty, let path = Bundle.main.path(forResource: code, ofType: "lproj"), let b = Bundle(path: path) {
            bundle = b
            UserDefaults.standard.set([code], forKey: "AppleLanguages")
        } else {
            bundle = .main
            UserDefaults.standard.removeObject(forKey: "AppleLanguages")
        }
    }
}

/// 取得介面文字。英文原文就是索引鍵，找不到翻譯時顯示英文。
func L(_ key: String) -> String {
    Localization.bundle.localizedString(forKey: key, value: key, table: nil)
}

/// 帶參數的介面文字，參數一律用 %@。
func L(_ key: String, _ args: Any...) -> String {
    String(format: L(key), arguments: args.map { "\($0)" as CVarArg })
}
