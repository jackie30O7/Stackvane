import AppKit

/// 在「終端機」執行更新：產生一個 .command 腳本再用終端機打開。
/// 這樣你看得到每一步的輸出，需要密碼時也能直接輸入；不需要任何特殊權限。
enum Updater {
    static let folder: URL = {
        let u = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("主控", isDirectory: true)
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        return u
    }()

    /// 更新選定的項目。macOS 系統更新會改成打開「軟體更新」設定。
    static func update(_ items: [Item]) {
        if items.contains(where: { $0.source == .macOS && $0.hasUpdate }) { openSoftwareUpdate() }
        let runnable = items.filter { $0.update != nil && $0.source != .macOS }
        guard !runnable.isEmpty else { return }
        do {
            let url = try writeScript(for: runnable)
            let terminal = URL(fileURLWithPath: "/System/Applications/Utilities/Terminal.app")
            NSWorkspace.shared.open([url], withApplicationAt: terminal, configuration: NSWorkspace.OpenConfiguration())
            Log.info("開始更新 \(runnable.count) 項")
        } catch {
            let a = NSAlert()
            a.messageText = "無法建立更新腳本"
            a.informativeText = error.localizedDescription
            a.runModal()
        }
    }

    static func openSoftwareUpdate() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Software-Update-Settings.extension")!)
    }

    static func writeScript(for items: [Item]) throws -> URL {
        // 舊的腳本留著沒用，先清掉
        if let old = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) {
            for f in old where f.pathExtension == "command" { try? FileManager.default.removeItem(at: f) }
        }
        let needsSudo = items.contains { $0.update?.sudo == true }
        let usesBrew = items.contains { $0.update?.program == "brew" }
        var s = """
        #!/bin/zsh
        # 由「主控」產生的更新腳本，執行完會自動刪除
        export PATH=\(Shell.quote(Shell.searchPath.joined(separator: ":")))
        export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1
        clear
        echo "=========================================="
        echo "🛠  主控：更新 \(items.count) 個項目"
        echo "=========================================="
        ok=0; fail=0; failed=()
        start=$(date +%s)

        """
        if needsSudo {
            s += """
            echo "🔐 App Store 的更新需要管理員權限，請輸入一次開機密碼："
            sudo -v || { echo "沒有取得權限，App Store 的項目會失敗"; }

            """
        }
        for (i, it) in items.enumerated() {
            guard let cmd = it.update else { continue }
            let label = "\(it.name)（\(it.version) → \(it.latest ?? "最新版")）"
            s += """
            echo ""
            printf '%s\\n' \(Shell.quote("▶ [\(i + 1)/\(items.count)] " + label))
            if \(cmd.shellLine); then ok=$((ok+1)); echo "✔ 完成"
            else fail=$((fail+1)); failed+=(\(Shell.quote(it.name))); echo "✘ 失敗"; fi

            """
        }
        if usesBrew {
            s += """
            echo ""
            echo "🧹 清除 Homebrew 的舊版本..."
            brew cleanup --prune=30 2>&1 | tail -n 1

            """
        }
        s += """
        secs=$(( $(date +%s) - start ))
        echo ""
        echo "=========================================="
        echo "🎉 成功 $ok 個，失敗 $fail 個，耗時 $((secs/60)) 分 $((secs%60)) 秒"
        for n in "${failed[@]}"; do echo "   ✘ $n"; done
        echo "=========================================="
        open -g "zhukong://refresh"
        rm -f "$0"
        echo "可以關掉這個視窗了。"

        """
        let url = folder.appendingPathComponent("更新-\(Int(Date().timeIntervalSince1970)).command")
        try s.write(to: url, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: url.path)
        return url
    }
}
