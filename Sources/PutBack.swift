import Foundation

/// 解除安裝後「放回去」：記下每個檔案原本在哪裡、在垃圾桶裡叫什麼，還沒清空垃圾桶之前都能還原。
extension Uninstaller {
    struct Removal: Codable, Equatable {
        struct Move: Codable, Equatable {
            var from: String
            var to: String
            var owner: String?     // 用管理員身分移走的：原本的擁有者（uid:gid），放回去時要還原，不然背景服務不會執行
        }
        var id = UUID().uuidString
        var date = Date()
        var name: String
        var app: String
        var byHomebrew: Bool       // App 本身由 Homebrew 移除，不在垃圾桶裡
        var moves: [Move] = []
    }

    static var removalFolder: String { Shell.home + "/Library/Application Support/Stackvane/Uninstalled" }

    private static func file(_ id: String, _ dir: String) -> String? { UUID(uuidString: id) == nil ? nil : "\(dir)/\(id).json" }

    static func save(_ r: Removal, in dir: String = removalFolder) -> Bool {
        let fm = FileManager.default
        try? fm.createDirectory(atPath: dir, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        guard let f = file(r.id, dir), let d = try? JSONEncoder().encode(r), fm.createFile(atPath: f, contents: d, attributes: [.posixPermissions: 0o600]) else { return false }
        // 只留最近 50 次
        let all = ((try? fm.contentsOfDirectory(atPath: dir)) ?? []).filter { $0.hasSuffix(".json") }.map { dir + "/" + $0 }
        if all.count > 50 {
            func date(_ p: String) -> Date { (try? fm.attributesOfItem(atPath: p)[.modificationDate] as? Date) ?? .distantPast }
            for old in all.sorted(by: { date($0) > date($1) }).dropFirst(50) { try? fm.removeItem(atPath: old) }
        }
        return true
    }

    static func removal(_ id: String, in dir: String = removalFolder) -> Removal? {
        file(id, dir).flatMap { FileManager.default.contents(atPath: $0) }.flatMap { try? JSONDecoder().decode(Removal.self, from: $0) }
    }

    static func forget(_ id: String, in dir: String = removalFolder) { if let f = file(id, dir) { try? FileManager.default.removeItem(atPath: f) } }

    /// 垃圾桶裡還有沒有可以放回去的。沒有權限看垃圾桶時當作有
    static func canPutBack(_ id: String?) -> Bool {
        guard let id, let r = removal(id) else { return false }
        return r.moves.contains { m in var s = stat(); return lstat(m.to, &s) == 0 || errno != ENOENT }
    }

    static func putBackJobID(_ id: String) -> String { Source.manual.rawValue + ":put-back-" + id }

    static func putBackJob(_ id: String) -> Item? {
        guard let r = removal(id), let exe = Bundle.main.executableURL?.path else { return nil }
        var x = Item(name: r.name, source: .manual, key: "put-back-" + id, version: "")
        x.path = r.app
        x.action = .restore
        x.update = Command(program: exe, args: ["--put-back", id])
        return x
    }

    /// 可以放回去的位置：解除安裝時碰得到的地方，或 App 本身；而且真的是從垃圾桶拿出來
    private static func mayRestore(_ m: Removal.Move, _ r: Removal, _ p: Places) -> Bool {
        guard m.to.hasPrefix(p.home + "/.Trash/") || m.to.hasPrefix("/Volumes/") && m.to.contains("/.Trashes/"), !m.to.contains("/../"), !m.from.contains("/../") else { return false }
        if m.from == r.app { return r.app.hasSuffix(".app") && !r.app.hasPrefix("/System/") }
        // 指令捷徑的規則要看它指向哪裡，現在它在垃圾桶裡
        let bin = [p.root + "/usr/local/bin", p.home + "/.local/bin"].contains((m.from as NSString).deletingLastPathComponent) && (linkTarget(m.to) ?? "").contains(".app/")
        return bin || allowed(m.from, p)
    }

    /// 放回原位。原本的位置已經有東西時不覆蓋。回傳結束代碼
    static func putBack(_ id: String, _ t: Tools = Tools(), in dir: String = removalFolder) -> Int32 {
        func say(_ s: String) { print(s); fflush(stdout) }
        guard var r = removal(id, in: dir) else { say("error: nothing to put back"); return 1 }
        let p = t.places, fm = FileManager.default
        say("Putting back…")
        var left: [Removal.Move] = [], done = 0
        for m in r.moves {
            guard mayRestore(m, r, p) else { say("\(m.from): not allowed"); left.append(m); continue }
            guard !exists(m.from) else { say("\(m.from): already exists"); left.append(m); continue }
            let parent = (m.from as NSString).deletingLastPathComponent
            try? fm.createDirectory(atPath: parent, withIntermediateDirectories: true)
            guard m.from == r.app || staysInside(m.from, p) else { say("\(m.from): not allowed"); left.append(m); continue }
            var why: String?
            if m.owner == nil {
                do { try fm.moveItem(atPath: m.to, toPath: m.from) } catch { why = error.localizedDescription }
            }
            if let owner = m.owner ?? (why != nil && exists(m.to) && !m.from.hasPrefix(p.home + "/") ? "" : nil) {
                why = t.run(Shell.sudo, ["-A", "/bin/mv", "-n", "--", m.to, m.from]) == 0 && exists(m.from) ? nil : why ?? "administrator rights needed"
                if why == nil, !owner.isEmpty { _ = t.run(Shell.sudo, ["-A", "/usr/sbin/chown", "-hR", owner, m.from]) }
            }
            if let why { say("\(m.from): \(why)"); left.append(m); continue }
            done += 1
            say("↩︎ \(m.from)")
        }
        if exists(r.app) { _ = t.run("/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister", [r.app]) }
        r.moves = left
        if left.isEmpty { forget(id, in: dir) } else { _ = save(r, in: dir); say("not-put-back: \(left.count)"); return 1 }
        say("Done: \(done) items put back")
        return 0
    }
}
