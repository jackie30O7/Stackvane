import AppKit

/// Stackvane 是不是還沒裝好：直接從磁碟映像檔（.dmg）打開，或下載後沒移動過、
/// 被 macOS 放到唯讀的暫時位置（App Translocation）執行。這兩種情況都沒辦法更新自己。
enum InstallPlace {
    static func isTemporary(_ path: String) -> Bool {
        if path.contains("/AppTranslocation/") { return true }
        // 外接硬碟也在 /Volumes 底下，但那是可以寫入的，只有唯讀的才算
        guard path.hasPrefix("/Volumes/") else { return false }
        return (try? URL(fileURLWithPath: path).resourceValues(forKeys: [.volumeIsReadOnlyKey]))?.volumeIsReadOnly == true
    }

    @MainActor static func explain() {
        let a = NSAlert()
        a.messageText = L("Move Stackvane to the Applications folder")
        a.informativeText = L("Stackvane is running from a temporary place, so it can't update itself or keep its permissions. Quit it, drag Stackvane to Applications, then open it from there.")
        a.addButton(withTitle: L("Quit and Open Applications"))
        a.addButton(withTitle: L("Not Now"))
        NSApp.activate(ignoringOtherApps: true)
        guard a.runModal() == .alertFirstButtonReturn else { return }
        NSWorkspace.shared.open(URL(fileURLWithPath: "/Applications"))
        NSApp.terminate(nil)
    }
}
