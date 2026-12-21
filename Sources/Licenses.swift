import AppKit

/// 換大版本要重新買授權的 App（一次買斷、大版本付費升級的軟體）。
/// 用 Homebrew cask 名稱或 bundle ID 比對；只在「大版本更新」時才提醒。
enum Licenses {
    /// Homebrew cask 名稱
    static let casks: Set<String> = [
        "alfred", "bartender", "little-snitch", "istat-menus", "bbedit", "default-folder-x", "keyboard-maestro",
        "hazel", "launchbar", "path-finder", "transmit", "forklift", "carbon-copy-cloner", "superduper",
        "daisydisk", "typinator", "soulver", "moom", "cleanshot", "sketch", "affinity-photo", "affinity-designer",
        "affinity-publisher", "parallels", "vmware-fusion", "dash", "rapidweaver", "tower", "kaleidoscope",
        "screenflow", "devonthink", "scrivener", "ulysses", "bettertouchtool", "textsoap", "popclip",
        "audio-hijack", "loopback", "fission", "airfoil", "farrago", "omnifocus", "omnigraffle", "omniplan",
        "omnioutliner", "mindnode", "iconjar", "pixelmator-pro", "capture-one", "dxo-photolab", "luminar-neo",
        "final-cut-pro", "logic-pro", "1password@7", "istatistica-pro", "macs-fan-control", "imazing",
    ]
    /// bundle ID 的開頭（App Store 或手動安裝的同一套軟體）
    static let bundlePrefixes = [
        "com.runningwithcrayons.Alfred", "com.surteesstudios.Bartender", "at.obdev.littlesnitch", "com.bjango.istatmenus",
        "com.barebones.bbedit", "com.stclairsoft.DefaultFolderX", "com.stairways.keyboardmaestro", "com.noodlesoft.Hazel",
        "at.obdev.LaunchBar", "com.cocoatech.PathFinder", "com.panic.Transmit", "com.binarynights.ForkLift",
        "com.bombich.ccc", "com.blacksmithsoftware.SuperDuper", "com.daisydiskapp", "com.macility.typinator",
        "app.soulver", "com.manytricks.Moom", "pl.maketheweb.cleanshotx", "com.bohemiancoding.sketch3",
        "com.seriflabs.affinity", "com.parallels.desktop", "com.kapeli.dashdoc", "com.fournova.Tower",
        "com.blackpixel.kaleidoscope", "net.telestream.screenflow", "com.devon-technologies.think",
        "com.literatureandlatte.scrivener", "com.hegenberg.BetterTouchTool", "com.rogueamoeba", "com.omnigroup.Omni",
        "com.ideasoncanvas.mindnode", "com.pixelmatorteam.pixelmator", "com.captureone",
    ]

    /// 這個更新可能要重新購買授權嗎？
    static func mayNeedNewLicense(_ it: Item) -> Bool {
        guard it.isMajorUpdate else { return false }
        if it.source == .brewCask, casks.contains(it.key) { return true }
        let id = it.detail
        return !id.isEmpty && bundlePrefixes.contains { id.hasPrefix($0) }
    }

    /// 更新前先提醒。回傳要繼續更新的項目；選「略過這個版本」的會記成已略過。
    @MainActor
    static func review(_ items: [Item]) -> [Item] {
        let paid = items.filter(mayNeedNewLicense)
        guard !paid.isEmpty else { return items }
        let a = NSAlert()
        a.alertStyle = .warning
        a.messageText = paid.count == 1
            ? L("“%@” may need a new license", paid[0].name)
            : L("%@ updates may need a new license", paid.count)
        a.informativeText = L("These are new major versions of paid apps. A license for the version you have usually doesn't cover them, and after updating the app may ask you to buy an upgrade.")
            + "\n\n" + paid.map { "• \($0.name): \($0.version) → \($0.latest ?? "")" }.joined(separator: "\n")
            + "\n\n" + L("Skipping hides this version until a newer one comes out. You can undo it in Settings.")
        if paid.count == 1, let p = paid[0].path, FileManager.default.fileExists(atPath: p) {
            a.icon = NSWorkspace.shared.icon(forFile: p)
        }
        a.addButton(withTitle: paid.count == 1 ? L("Skip This Version (Recommended)") : L("Skip These Versions (Recommended)"))
        a.addButton(withTitle: L("Update Anyway"))
        NSApp.activate(ignoringOtherApps: true)
        if a.runModal() == .alertFirstButtonReturn {
            for it in paid { Skips.skip(it) }
            let ids = Set(paid.map(\.id))
            return items.filter { !ids.contains($0.id) }
        }
        return items
    }
}
