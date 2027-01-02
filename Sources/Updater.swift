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
    static func prepareAskpass(token: String = "") {
        let exe = Bundle.main.executableURL?.path ?? "/Applications/Stackvane.app/Contents/MacOS/Stackvane"
        let tok = token.isEmpty ? "" : " --token \(Shell.quote(token))"
        let s = "#!/bin/sh\nexec \(Shell.quote(exe)) --askpass\(tok) \"$@\"\n"
        if (try? String(contentsOf: askpassURL, encoding: .utf8)) != s {
            try? s.write(to: askpassURL, atomically: true, encoding: .utf8)
        }
        try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: askpassURL.path)
        // 舊版留下的終端機更新腳本
        if let old = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) {
            for f in old where f.pathExtension == "command" { try? FileManager.default.removeItem(at: f) }
        }
    }

    /// 正在更新的項目，給 --askpass 的密碼視窗顯示（只寫名稱，不寫密碼）
    static var askpassContextURL: URL { folder.appendingPathComponent("askpass-context.txt") }
    static func setAskpassContext(_ item: Item?) {
        // 第一行：名稱（來源）；第二行：App 的路徑（拿來顯示圖示）
        if let item { try? "\(item.name)（\(item.source.title)）\n\(item.path ?? "")".write(to: askpassContextURL, atomically: true, encoding: .utf8) }
        else { try? FileManager.default.removeItem(at: askpassContextURL) }
    }

    /// 密碼視窗的內容：每個項目一列（App 圖示 + 名稱 + 來源），下面是密碼欄
    @MainActor
    static func passwordAccessory(_ rows: [(name: String, path: String?)], field: NSSecureTextField, remember: NSButton? = nil) -> NSView {
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 6
        for r in rows.prefix(8) {
            let icon = NSImageView(image: r.path.flatMap { FileManager.default.fileExists(atPath: $0) ? NSWorkspace.shared.icon(forFile: $0) : nil }
                                   ?? NSImage(systemSymbolName: "shippingbox", accessibilityDescription: nil) ?? NSImage())
            icon.translatesAutoresizingMaskIntoConstraints = false
            icon.widthAnchor.constraint(equalToConstant: 28).isActive = true
            icon.heightAnchor.constraint(equalToConstant: 28).isActive = true
            let label = NSTextField(labelWithString: r.name)
            label.font = .systemFont(ofSize: 13, weight: .semibold)
            label.lineBreakMode = .byTruncatingTail
            let row = NSStackView(views: [icon, label])
            row.spacing = 8
            stack.addArrangedSubview(row)
        }
        if rows.count > 8 { stack.addArrangedSubview(NSTextField(labelWithString: L("…and %@ more", rows.count - 8))) }
        field.translatesAutoresizingMaskIntoConstraints = false
        field.widthAnchor.constraint(equalToConstant: 280).isActive = true
        stack.setCustomSpacing(12, after: stack.arrangedSubviews.last ?? stack)
        stack.addArrangedSubview(field)
        if let remember { stack.addArrangedSubview(remember) }
        stack.frame = NSRect(origin: .zero, size: stack.fittingSize)
        return stack
    }

    static func openSoftwareUpdate() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Software-Update-Settings.extension")!)
    }

    /// Stackvane --askpass：顯示密碼視窗，把輸入的密碼印到 stdout 給 sudo。按取消回傳 1。
    @MainActor
    static func runAskpass() -> Never {
        // 先問 Stackvane 本體：這一輪已經輸入過密碼就直接用，不再跳視窗
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--token"), i + 1 < args.count, let pw = AskpassServer.request(token: args[i + 1]) {
            if pw.isEmpty { exit(1) }
            FileHandle.standardOutput.write(Data((pw + "\n").utf8))
            exit(0)
        }
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        Localization.apply()
        app.activate(ignoringOtherApps: true)
        let a = NSAlert()
        a.messageText = L("Stackvane needs administrator rights")
        let field = NSSecureTextField(frame: NSRect(x: 0, y: 0, width: 280, height: 24))
        field.placeholderString = L("Login password")
        let ctx = (try? String(contentsOf: askpassContextURL, encoding: .utf8))?.components(separatedBy: "\n") ?? []
        if let what = ctx.first, !what.isEmpty {
            a.informativeText = L("This update needs your login password to install. It is passed only to macOS (sudo) and is not saved.")
            a.accessoryView = passwordAccessory([(what, ctx.count > 1 && !ctx[1].isEmpty ? ctx[1] : nil)], field: field)
        } else {
            a.informativeText = L("Some updates need your login password to install. It is passed only to macOS (sudo) and is not saved.")
            a.accessoryView = field
        }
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
