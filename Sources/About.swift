import Foundation

/// 作者、GitHub 頁面，以及借用了誰的資料或程式碼（詳細授權見 THIRD_PARTY_NOTICES.md）
enum About {
    static let author = "Jackie30O7"
    static let authorPage = URL(string: "https://github.com/jackie30O7")!
    static let repository = URL(string: "https://github.com/jackie30O7/Stackvane")!
    static let bugReport = URL(string: "https://github.com/jackie30O7/Stackvane/issues/new/choose")!
    /// 作者的 Homebrew tap：「作者的軟體」從這裡讀，新軟體放上去就會自動出現
    static let tap = "jackie30O7/tap"
    static var version: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—" }

    struct Credit { let name: String; let url: URL; let what: String }
    static let credits: [Credit] = [
        Credit(name: "Applite", url: URL(string: "https://github.com/milanvarady/Applite")!, what: "running commands safely"),
        Credit(name: "DuoUpdater", url: URL(string: "https://github.com/jizhi0v0/duo-updater")!, what: "vendor update recipes"),
        Credit(name: "Installomator", url: URL(string: "https://github.com/Installomator/Installomator")!, what: "app download data"),
        Credit(name: "Homebrew Cask", url: URL(string: "https://github.com/Homebrew/homebrew-cask")!, what: "app version data"),
        Credit(name: "OpenUpdater", url: URL(string: "https://github.com/chenasraf/OpenUpdater")!, what: "community recipes"),
        Credit(name: "Claude Code", url: URL(string: "https://claude.com/claude-code")!, what: "written with"),
    ]
}
