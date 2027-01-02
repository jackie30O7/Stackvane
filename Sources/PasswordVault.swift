import AppKit
import OpenDirectory
import Security

/// 管理員密碼要不要記住。預設每次都問；使用者選擇記住時，存在這台 Mac 的鑰匙圈，不會同步到 iCloud。
@MainActor
final class PasswordVault: ObservableObject {
    static let shared = PasswordVault()
    @Published private(set) var saved = false

    private init() { refresh() }

    func refresh() {
        let s = Self.keychain.exists()
        if s != saved { saved = s }
    }

    /// 存起來的密碼。改過登入密碼、已經不對的就刪掉，改成重新詢問
    func password() -> String? {
        guard let p = Self.keychain.load() else { return nil }
        guard Self.verify(p) else { forget(); return nil }
        return p
    }

    /// 確認過是對的才存
    @discardableResult
    func save(_ p: String) -> Bool {
        let ok = !p.isEmpty && Self.verify(p) && Self.keychain.save(p)
        refresh()
        return ok
    }

    func forget() { Self.keychain.delete(); refresh() }

    /// 在設定或權限精靈裡選擇「儲存在鑰匙圈」
    func askAndSave() {
        var wrong = false
        while true {
            let a = NSAlert()
            a.messageText = L("Administrator password")
            a.informativeText = (wrong ? L("The password was incorrect. Try again.") + "\n\n" : "") + L("Enter your login password to save it in the Keychain:")
            let field = NSSecureTextField(frame: NSRect(x: 0, y: 0, width: 280, height: 24))
            field.placeholderString = L("Login password")
            a.accessoryView = field
            a.addButton(withTitle: L("Save in Keychain"))
            a.addButton(withTitle: L("Cancel"))
            a.window.initialFirstResponder = field
            NSApp.activate(ignoringOtherApps: true)
            guard a.runModal() == .alertFirstButtonReturn else { return }
            if Self.verify(field.stringValue) {
                if save(field.stringValue) { return }
                let e = NSAlert()
                e.messageText = L("The password could not be saved in the Keychain.")
                e.runModal()
                return
            }
            wrong = true
        }
    }

    // MARK: 存取

    struct Keychain {
        var exists: () -> Bool
        var load: () -> String?
        var save: (String) -> Bool
        var delete: () -> Void

        /// 系統的鑰匙圈。只有簽章相同的 Stackvane 讀得到，其他程式要讀時 macOS 會先問使用者
        static func system(_ service: String = "local.stackvane.administrator") -> Keychain {
            let base: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: NSUserName()]
            func with(_ more: [String: Any]) -> CFDictionary { base.merging(more) { _, b in b } as CFDictionary }
            return Keychain(
                exists: { SecItemCopyMatching(base as CFDictionary, nil) == errSecSuccess },
                load: {
                    var r: CFTypeRef?
                    guard SecItemCopyMatching(with([kSecReturnData as String: true]), &r) == errSecSuccess, let d = r as? Data else { return nil }
                    return String(data: d, encoding: .utf8)
                },
                save: { p in
                    // 先刪再加：舊的那筆可能是別的簽章建立的，存取權限不對
                    SecItemDelete(base as CFDictionary)
                    return SecItemAdd(with([kSecValueData as String: Data(p.utf8), kSecAttrLabel as String: "Stackvane", kSecAttrSynchronizable as String: false]), nil) == errSecSuccess
                },
                delete: { SecItemDelete(base as CFDictionary) })
        }
    }

    #if DEBUG
    // 自動測試不碰真的鑰匙圈和密碼
    static var testSaved: String?
    static var testCorrect = "right"
    static let keychain = Keychain(exists: { testSaved != nil }, load: { testSaved }, save: { testSaved = $0; return true }, delete: { testSaved = nil })
    static func verify(_ p: String) -> Bool { p == testCorrect }
    #else
    static let keychain = Keychain.system()
    /// 請 macOS 確認是不是這個帳號的登入密碼
    static func verify(_ p: String) -> Bool {
        guard !p.isEmpty, let node = try? ODNode(session: ODSession.default(), type: ODNodeType(kODNodeTypeAuthentication)),
              let me = try? node.record(withRecordType: kODRecordTypeUsers, name: NSUserName(), attributes: nil) else { return false }
        return (try? me.verifyPassword(p)) != nil
    }
    #endif
}
