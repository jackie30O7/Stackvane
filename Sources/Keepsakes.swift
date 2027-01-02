import Foundation

/// 刪掉就拿不回來的資料：虛擬機、聊天紀錄、密碼庫、瀏覽器的書籤等，可能只存在這台 Mac 上。
/// 解除安裝時照樣列出來，但不預先勾選，由使用者自己決定。沒辦法確認有沒有的，也不預先勾選。
enum Keepsakes {
    /// 資料夾名稱（小寫，去掉「group.」和開發者代號）。只比對放資料的位置，快取和紀錄檔不算
    private static let names: Set<String> = [
        // 虛擬機和容器
        "com.docker.docker", "com.docker", "docker", "parallels", "com.parallels.desktop.console", "com.vmware.fusion", "vmware fusion", "virtualbox", "com.utmapp.utm", "utm",
        "orbstack", "dev.kdrag0n.macvirt", "dev.orbstack", "virtualbuddy", "codes.rambo.virtualbuddy", ".orbstack", ".colima", ".lima", ".vagrant.d", ".virtualbox", "crossover", "com.isaacmarovitz.whisky",
        // 聊天
        "jp.naver.line.mac", "net.whatsapp.whatsapp", "net.whatsapp.whatsapp.shared", "whatsapp", "signal", "ru.keepcoder.telegram", "telegram desktop", "org.telegram.desktop", "com.tencent.xinwechat",
        "com.tencent.qq", "com.kakao.kakaotalkmac", "viberpc", "threema", "wire", "element", "session",
        // 郵件
        "thunderbird", "postbox", "office", "com.microsoft.outlook", "readdle.spark", "com.readdle.smartemail-mac", "airmail", "it.bloop.airmail2", "eudora", "protonmail",
        // 密碼和錢包
        "keepassxc", "org.keepassxc.keepassxc", "enpass", "in.sinew.enpass-desktop", "in.sinew.enpass-desktop.app", "com.1password.1password", "com.agilebits", "strongbox", "com.strongbox", "com.markmcguill.strongbox.mac",
        "authy desktop", "com.twofasapp", "exodus", "electrum", ".electrum", "ledger live", "bitcoin", "monero", "trezor suite",
        // 瀏覽器
        "firefox", "google", "chrome", "chromium", "bravesoftware", "brave-browser", "microsoft edge", "vivaldi", "arc", "zen", "com.operasoftware.opera", "librewolf", "waterfox", "tor browser-data", "orion",
        // 筆記、研究和資料庫
        "joplin-desktop", "anytype", "standard notes", "net.shinyfrog.bear", "zotero", "calibre", "logseq", ".logseq", "com.logseq.logseq", "appflowy", "com.appflowy.appflowy.flutter", "dayone", "5u8ns4gx82.dayoneapp2",
        "postgres", "com.tinyapp.dbngin", "dbngin", "mysql", "mongodb", "notion", "devonthink 3", "devonthink",
        // 遊戲存檔
        "minecraft", "steam", "openemu", "dolphin", "retroarch", "epic",
    ]
    /// 虛擬硬碟、密碼庫這類檔案
    private static let extensions: Set<String> = ["raw", "qcow2", "vmdk", "vdi", "vhd", "vhdx", "utm", "pvm", "vmwarevm", "vbox", "kdbx", "sparsebundle", "sparseimage", "photoslibrary"]
    /// 名稱就說明是備份或存檔的資料夾
    private static let folders: Set<String> = ["backup", "backups", "saves", "savegames", "save games", "saved games"]

    /// 檢查的結果。看不完或看不到時不能當成沒有，要讓使用者知道
    enum Verdict: Equatable { case none, found, noAccess, tooMany }

    /// 最多看這麼多個檔案
    static let limit = 20_000

    /// canRead：能不能看其他 App 沙盒裡的內容。不能時只看名稱，不去讀，不然 macOS 會跳詢問視窗
    static func check(_ path: String, _ p: Uninstaller.Places = .init(), canRead: Bool = true, limit: Int = limit) -> Verdict {
        let name = (path as NSString).lastPathComponent.lowercased()
        let lib = p.library + "/"
        let place = path.hasPrefix(lib) ? path.dropFirst(lib.count).split(separator: "/").first.map(String.init) ?? "" : ""
        let isData = ["Application Support", "Containers", "Group Containers"].contains(place) || !path.hasPrefix(lib) && path.hasPrefix(p.home + "/.")
        // 「.cache」和當機報告這類不是使用者的資料
        guard isData, !path.hasPrefix(p.home + "/.cache/"), !path.contains("/CrashReporter/"), !path.contains("/com.apple.") else { return .none }
        if names.contains(name) || names.contains(Uninstaller.ungrouped(name)) { return .found }
        guard isFolder(path) else { return .none }
        guard canRead || !Uninstaller.isPrivateData(path, p) else { return .noAccess }
        var blocked = false
        func list(_ d: String) -> [String] {
            if let l = try? FileManager.default.contentsOfDirectory(atPath: d) { return l }
            if Uninstaller.exists(d) { blocked = true }      // 在，但是讀不到
            return []
        }
        // 沙盒 App 的「文件」資料夾
        if place == "Containers", list(path + "/Data/Documents").contains(where: { !$0.hasPrefix(".") }) { return .found }
        // 往下看兩層就好
        var left = limit, level = [path]
        for _ in 0..<2 {
            var next: [String] = []
            for dir in level {
                for f in list(dir) {
                    left -= 1
                    guard left >= 0 else { return .tooMany }
                    let low = f.lowercased(), full = dir + "/" + f
                    if extensions.contains((low as NSString).pathExtension) { return .found }
                    guard isFolder(full) else { continue }
                    if folders.contains(low), !list(full).isEmpty { return .found }
                    next.append(full)
                }
            }
            level = next
        }
        return blocked ? .noAccess : .none
    }

    /// 真的資料夾；捷徑不跟過去
    private static func isFolder(_ p: String) -> Bool { var s = stat(); return lstat(p, &s) == 0 && s.st_mode & S_IFMT == S_IFDIR }
}
