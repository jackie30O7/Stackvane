import AppKit

/// 更新需要管理員權限時的處理（不開終端機）。
///
/// sudo 和 Homebrew 都支援 SUDO_ASKPASS：要密碼時會執行這個程式，讀它印出來的密碼。
/// Stackvane 把自己當成 askpass 程式（Stackvane --askpass），跳出一個輸入密碼的視窗；
/// 密碼由你自己輸入，只交給 sudo，Stackvane 不會存下來。這個做法參考 Applite（MIT）。
enum Updater {
    static let folder: URL = {
        let u = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Stackvane", isDirectory: true)
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        return u
    }()

    static var askpassURL: URL { folder.appendingPathComponent("askpass.sh") }
    static var askpassEnv: [String: String] { ["SUDO_ASKPASS": askpassURL.path] }

    /// 寫一個小腳本，讓 sudo 呼叫 Stackvane 的密碼視窗（App 路徑改變時也會跟著更新）。
    static func prepareAskpass() {
        let exe = Bundle.main.executableURL?.path ?? "/Applications/自製小工具/Stackvane.app/Contents/MacOS/Stackvane"
        let s = "#!/bin/sh\nexec \(Shell.quote(exe)) --askpass \"$@\"\n"
        if (try? String(contentsOf: askpassURL, encoding: .utf8)) != s {
            try? s.write(to: askpassURL, atomically: true, encoding: .utf8)
        }
        try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: askpassURL.path)
        // 舊版留下的終端機更新腳本
        if let old = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) {
            for f in old where f.pathExtension == "command" { try? FileManager.default.removeItem(at: f) }
        }
    }

    static func openSoftwareUpdate() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Software-Update-Settings.extension")!)
    }

    /// Stackvane --askpass：顯示密碼視窗，把輸入的密碼印到 stdout 給 sudo。按取消回傳 1。
    @MainActor
    static func runAskpass() -> Never {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        Localization.apply()
        app.activate(ignoringOtherApps: true)
        let a = NSAlert()
        a.messageText = L("Stackvane needs administrator rights")
        a.informativeText = L("Some updates need your login password to install. It is passed only to macOS (sudo) and is not saved.")
        let field = NSSecureTextField(frame: NSRect(x: 0, y: 0, width: 280, height: 24))
        field.placeholderString = L("Login password")
        a.accessoryView = field
        a.addButton(withTitle: L("OK"))
        a.addButton(withTitle: L("Cancel"))
        a.window.initialFirstResponder = field
        a.window.level = .floating
        let ok = a.runModal() == .alertFirstButtonReturn
        if ok {
            FileHandle.standardOutput.write((field.stringValue + "\n").data(using: .utf8)!)
            exit(0)
        }
        exit(1)
    }
}
