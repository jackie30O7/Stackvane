import Foundation

/// 「查詢管道」：自製 App 和從網頁下載的 App 是透過這些地方查新版本的。
/// 它們不是獨立的來源（項目還是算在「自製」或「手動安裝」），但可以在設定裡個別關掉。
enum Channel: String, CaseIterable {
    // 程式碼託管平台
    case github, gitee, jihulab, gitlab, gitea, selfHosted
    // 網頁下載 App 的版本資料
    case appFeed, vendor, openUpdater, installomator, cask

    static let codeHosts: [Channel] = [.github, .gitee, .jihulab, .gitlab, .gitea, .selfHosted]
    static let webSources: [Channel] = [.appFeed, .vendor, .openUpdater, .installomator, .cask]

    var title: String {
        switch self {
        case .github: return "GitHub"
        case .gitee: return "Gitee"
        case .jihulab: return L("JihuLab (Jihu GitLab)")
        case .gitlab: return "GitLab"
        case .gitea: return "Codeberg / Gitea / Forgejo"
        case .selfHosted: return L("Self-hosted code hosts")
        case .appFeed: return L("The app's own update feed (Sparkle, Electron)")
        case .vendor: return L("Makers' servers")
        case .openUpdater: return L("OpenUpdater community recipes")
        case .installomator: return "Installomator"
        case .cask: return L("Homebrew Cask data")
        }
    }

    var symbol: String {
        switch self {
        case .github, .gitee, .jihulab, .gitlab, .gitea: return "chevron.left.forwardslash.chevron.right"
        case .selfHosted: return "server.rack"
        case .appFeed: return "arrow.down.app"
        case .vendor: return "building.2"
        case .openUpdater: return "person.3"
        case .installomator: return "list.bullet.rectangle"
        case .cask: return "mug"
        }
    }

    /// 這個程式碼專案走哪個管道
    static func of(_ r: CodeRepo) -> Channel {
        switch (r.kind, r.host) {
        case (.github, _): return .github
        case (.gitee, _): return .gitee
        case (_, "jihulab.com"): return .jihulab
        case (.gitlab, _): return .gitlab
        case (.gitea, _): return .gitea
        default: return .selfHosted
        }
    }

    /// 這個更新來源最後會用哪個管道查
    static func of(_ f: AppFeeds.Feed) -> Channel {
        switch f {
        case .vendor: return .vendor
        case .recipe: return .openUpdater
        case .sparkle, .electron: return .appFeed
        case .repo(let r): return of(r)
        case .json: return .installomator
        case .cask: return .cask
        }
    }

    // MARK: 開關（預設全部打開）

    private static let key = "disabledChannels"
    static var disabled: Set<Channel> {
        get { Set((UserDefaults.standard.string(forKey: key) ?? "").split(separator: ",").compactMap { Channel(rawValue: String($0)) }) }
        set { UserDefaults.standard.set(newValue.map(\.rawValue).sorted().joined(separator: ","), forKey: key) }
    }
    var isOn: Bool { !Channel.disabled.contains(self) }
}
