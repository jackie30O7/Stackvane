import Foundation

/// 程式是從哪裡來、由誰管理。
enum Source: String, CaseIterable, Identifiable, Hashable {
    case appStore, brewCask, setapp, manual, selfMade, apple
    case brewFormula, npm, pip, uv, cargo, go, rustup, vscode
    case gem, pipx, mise, macports, nix, conda
    case macOS

    var id: String { rawValue }

    var title: String {
        switch self {
        case .appStore: "App Store"
        case .brewCask: L("Homebrew Apps")
        case .setapp: "Setapp"
        case .manual: L("Installed Manually")
        case .selfMade: L("Self-made")
        case .apple: L("Built-in Apple Apps")
        case .brewFormula: L("Homebrew Command Line")
        case .npm: L("npm Global")
        case .pip: "pip"
        case .uv: L("uv Tools")
        case .cargo: "Cargo"
        case .go: "Go"
        case .rustup: L("Rust Toolchains")
        case .vscode: L("VS Code Extensions")
        case .gem: "RubyGems"
        case .pipx: "pipx"
        case .mise: "mise"
        case .macports: "MacPorts"
        case .nix: "Nix"
        case .conda: "conda"
        case .macOS: "macOS"
        }
    }

    var symbol: String {
        switch self {
        case .appStore: "bag"
        case .brewCask: "mug"
        case .setapp: "square.grid.3x3.square"
        case .manual: "arrow.down.app"
        case .selfMade: "hammer"
        case .apple: "apple.logo"
        case .brewFormula: "terminal"
        case .npm: "shippingbox"
        case .pip: "p.circle"
        case .uv: "bolt"
        case .cargo: "cube"
        case .go: "g.circle"
        case .rustup: "gearshape.2"
        case .vscode: "puzzlepiece.extension"
        case .gem: "diamond"
        case .pipx: "shippingbox.circle"
        case .mise: "slider.horizontal.3"
        case .macports: "ferry"
        case .nix: "snowflake"
        case .conda: "leaf"
        case .macOS: "desktopcomputer"
        }
    }

    enum Group: String, CaseIterable {
        case apps, dev, system
        var title: String { self == .apps ? L("Apps") : self == .dev ? L("Developer Tools") : L("System") }
    }

    var group: Group {
        switch self {
        case .appStore, .brewCask, .setapp, .manual, .selfMade, .apple: .apps
        case .brewFormula, .npm, .pip, .uv, .cargo, .go, .rustup, .vscode,
             .gem, .pipx, .mise, .macports, .nix, .conda: .dev
        case .macOS: .system
        }
    }

    /// 這個來源要用哪個指令檢查，用來判斷這台電腦有沒有裝。nil 表示一定存在。
    var tool: String? {
        switch self {
        case .appStore: "mas"
        case .brewCask, .brewFormula: "brew"
        case .npm: "npm"
        case .pip: "pip3"
        case .uv: "uv"
        case .cargo: "cargo"
        case .go: "go"
        case .rustup: "rustup"
        case .vscode: "code"
        case .gem: "gem"
        case .pipx: "pipx"
        case .mise: "mise"
        case .macports: "port"
        case .nix: "nix"
        case .conda: "conda"
        default: nil
        }
    }
}

/// 一個已安裝的項目（App、套件、擴充套件…）。
struct Item: Identifiable, Hashable {
    /// 這個項目排進佇列時要做的事（清單裡的項目都是 update）
    enum Action: String { case update, install, remove, restore }
    var action = Action.update
    var id: String { baseID + (copy > 0 ? "#\(copy)" : "") }
    var baseID: String { source.rawValue + ":" + key }
    var copy = 0                    // 同一個項目在電腦上的第幾份（例如 App 放了兩份），讓 id 不重複
    var name: String
    var source: Source
    var key: String                 // cask/formula 名稱、App Store ID、npm 套件名…
    var version: String
    var latest: String? = nil       // 有新版本時才有值
    var skippedVersion: String? = nil  // 使用者略過的新版本（見 Skips）
    var neverUpdates = false        // 使用者選了「永遠不顯示更新」（見 Skips）
    var vendor: String = ""
    var path: String? = nil         // App 所在位置
    var homepage: String? = nil
    var detail: String = ""
    var isDependency = false        // 被其他套件拉進來的相依套件
    var mayAskPassword = false      // 更新時可能要管理員密碼（安裝程式 pkg、系統服務等）
    var managedBy: String? = nil    // 由別的工具管理時的說明（例如 Homebrew 管 pip 的套件）
    var update: Command? = nil      // 用哪個指令更新；nil 表示 Stackvane 不負責更新
    var module: String? = nil       // Go：程式所屬的模組（一個模組可以有好幾支程式）
    var repo: CodeRepo? = nil       // 自製 App：程式碼託管平台上的專案（GitHub、Gitee、Codeberg、GitLab…）
    var sourceDir: String? = nil    // 自製 App：本機原始碼資料夾
    var updatesItself = false       // App 內建自動更新（例如 Sparkle）
    var feed: AppFeeds.Feed? = nil  // 從網頁下載的 App：它自己的更新來源
    var downloadPage: String? = nil // 有新版時要去的下載頁面

    var downloadURL: String? = nil  // Homebrew 記錄的下載網址，用來找出專案
    var notesPage: String? = nil    // 社群食譜記錄的更新說明頁

    var hasUpdate: Bool { latest != nil }

    /// Stackvane 沒辦法更新這一項的原因；nil 表示可以更新（或隨 macOS 更新的 Apple App）
    var cantUpdateReason: String? {
        if update != nil || source == .macOS || source == .apple { return nil }
        if let m = managedBy { return m }
        switch source {
        case .manual:
            if feed != nil { return nil }
            return updatesItself ? L("Updates itself inside the app; Stackvane can't check its version yet")
                                 : L("No update source found; downloaded from a website")
        case .selfMade:
            return L("No source folder with git and build.sh found, so Stackvane can't check it")
        case .appStore:
            return L("App Store ID not found")
        default:
            return L("Stackvane has no update command for this")
        }
    }

    // 給表格排序用（都要是 String）
    var sortName: String { name.lowercased() }
    var sortSource: String { source.title }
    var sortLatest: String { latest ?? "" }

    /// 大版本號變了（例如 5.x → 6.x），付費軟體可能要重新買授權。
    var isMajorUpdate: Bool {
        guard let latest else { return false }
        func major(_ v: String) -> String {
            let s = v.hasPrefix("v") ? String(v.dropFirst()) : v
            return String(s.prefix { $0.isNumber })
        }
        let a = major(version), b = major(latest)
        return !a.isEmpty && !b.isEmpty && a != b
    }
}

/// 一個要在終端機執行的指令。
struct Command: Hashable {
    var program: String
    var args: [String]
    var sudo = false

    var shellLine: String {
        let parts = ([program] + args).map(Shell.quote).joined(separator: " ")
        return sudo ? "sudo " + parts : parts
    }
}
