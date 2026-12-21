import AppKit
import Combine
import ServiceManagement
import SwiftUI

/// 更新前的確認對話框。
@MainActor
enum Actions {
    static func confirmAndUpdate(_ items: [Item]) {
        guard !items.isEmpty else { return }
        let major = items.filter(\.isMajorUpdate)
        let a = NSAlert()
        a.messageText = items.count == 1 ? "要更新「\(items[0].name)」嗎？" : "要更新這 \(items.count) 個項目嗎？"
        var text = items.prefix(12).map { "• \($0.name)：\($0.version) → \($0.latest ?? "最新版")\($0.isMajorUpdate ? " ⚠️" : "")" }
            .joined(separator: "\n")
        if items.count > 12 { text += "\n…還有 \(items.count - 12) 個" }
        if !major.isEmpty {
            text += "\n\n⚠️ 有 \(major.count) 個大版本更新：通常改動較大，少數付費軟體（例如 Alfred）換大版本要重新購買授權。"
        }
        if items.contains(where: { $0.update?.sudo == true }) { text += "\n\n🔐 App Store 的項目需要輸入一次開機密碼。" }
        if items.contains(where: { $0.source == .macOS }) { text += "\n\nmacOS 系統更新會打開「軟體更新」設定。" }
        text += "\n\n更新會在「終端機」進行，你可以看到每一步。"
        a.informativeText = text
        a.addButton(withTitle: "開始更新")
        a.addButton(withTitle: "取消")
        NSApp.activate(ignoringOtherApps: true)
        if a.runModal() == .alertFirstButtonReturn { Updater.update(items) }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private var window: NSWindow?
    private var timer: Timer?
    private var bag = Set<AnyCancellable>()
    private let store = Store.shared
    private static let checkInterval: TimeInterval = 6 * 60 * 60   // 每 6 小時自動檢查一次

    func applicationDidFinishLaunching(_ note: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.image = NSImage(systemSymbolName: "square.stack.3d.up", accessibilityDescription: "主控")
        statusItem.button?.imagePosition = .imageLeading
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu

        // 項目或檢查狀態變了就更新選單列上的數字
        store.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] in DispatchQueue.main.async { self?.updateBadge() } }
            .store(in: &bag)

        NSAppleEventManager.shared().setEventHandler(self, andSelector: #selector(handleURL(_:reply:)),
                                                     forEventClass: AEEventClass(kInternetEventClass),
                                                     andEventID: AEEventID(kAEGetURL))

        setUpMainMenu()
        store.refresh(checkUpdates: true)
        timer = Timer.scheduledTimer(withTimeInterval: Self.checkInterval, repeats: true) { _ in
            Task { @MainActor in Store.shared.refresh(checkUpdates: true) }
        }
    }

    private func updateBadge() {
        let n = store.updateCount
        statusItem.button?.title = n > 0 ? " \(n)" : ""
        statusItem.button?.toolTip = store.checking ? "主控：正在檢查更新…" : (n > 0 ? "主控：\(n) 個可更新" : "主控：全部都是最新版")
    }

    /// 更新腳本跑完會打開 zhukong://refresh，讓主控重新整理。
    @objc private func handleURL(_ event: NSAppleEventDescriptor, reply: NSAppleEventDescriptor) {
        guard let s = event.paramDescriptor(forKeyword: keyDirectObject)?.stringValue,
              let u = URL(string: s), u.scheme == "zhukong" else { return }
        if u.host == "refresh" { store.refresh(checkUpdates: true) }
        if u.host == "open" { openWindow() }
        // 測試用：把主視窗畫成圖片，存到 ~/Library/Application Support/主控/snapshot.png
        if u.host == "snapshot", let v = window?.contentView, let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) {
            v.cacheDisplay(in: v.bounds, to: rep)
            try? rep.representation(using: .png, properties: [:])?.write(to: Updater.folder.appendingPathComponent("snapshot.png"))
        }
    }

    // MARK: 選單（每次打開時重建，數字才會是最新的）

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let n = store.updateCount
        let header: String
        if store.loading { header = "正在讀取清單…" }
        else if store.checking { header = "正在檢查更新…（目前 \(n) 個可更新）" }
        else { header = n > 0 ? "\(n) 個可更新" : "全部都是最新版 ✓" }
        let h = NSMenuItem(title: header, action: nil, keyEquivalent: "")
        h.isEnabled = false
        menu.addItem(h)
        if let d = store.lastChecked, !store.checking {
            let t = NSMenuItem(title: "上次檢查：" + d.formatted(date: .omitted, time: .shortened), action: nil, keyEquivalent: "")
            t.isEnabled = false
            menu.addItem(t)
        }

        // 列出前 10 個可更新的項目，點了就更新那一個
        let ups = store.items.filter(\.hasUpdate)
        if !ups.isEmpty {
            menu.addItem(.separator())
            for it in ups.prefix(10) {
                let mi = NSMenuItem(title: "\(it.name)  \(it.version) → \(it.latest ?? "")\(it.isMajorUpdate ? " ⚠️" : "")",
                                    action: #selector(updateOne(_:)), keyEquivalent: "")
                mi.target = self
                mi.representedObject = it.id
                mi.image = store.icon(for: it) ?? NSImage(systemSymbolName: it.source.symbol, accessibilityDescription: nil)
                mi.toolTip = it.source.title
                menu.addItem(mi)
            }
            if ups.count > 10 {
                let more = NSMenuItem(title: "…還有 \(ups.count - 10) 個，打開主控查看", action: #selector(openWindowAction), keyEquivalent: "")
                more.target = self
                menu.addItem(more)
            }
        }

        menu.addItem(.separator())
        add(menu, "打開主控…", #selector(openWindowAction), "o")
        let all = add(menu, n > 0 ? "全部更新（\(store.updatable.count)）…" : "全部更新…", #selector(updateAll), "u")
        all.isEnabled = !store.updatable.isEmpty
        let chk = add(menu, "立即檢查更新", #selector(checkNow), "r")
        chk.isEnabled = !store.loading && !store.checking
        menu.addItem(.separator())
        let login = add(menu, "開機時自動啟動", #selector(toggleLogin), "")
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        add(menu, "結束主控", #selector(NSApplication.terminate(_:)), "q").target = NSApp
    }

    @discardableResult
    private func add(_ menu: NSMenu, _ title: String, _ sel: Selector, _ key: String) -> NSMenuItem {
        let mi = NSMenuItem(title: title, action: sel, keyEquivalent: key)
        mi.target = self
        menu.addItem(mi)
        return mi
    }

    @objc private func updateOne(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String, let it = store.items.first(where: { $0.id == id }) else { return }
        Actions.confirmAndUpdate([it])
    }
    @objc private func updateAll() { Actions.confirmAndUpdate(store.updatable) }
    @objc private func checkNow() { store.refresh(checkUpdates: true) }
    @objc private func openWindowAction() { openWindow() }

    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() }
            else { try SMAppService.mainApp.register() }
        } catch {
            let a = NSAlert()
            a.messageText = "無法變更開機自動啟動"
            a.informativeText = error.localizedDescription
            a.runModal()
        }
    }

    /// 只放在選單列的 App 沒有標準選單，視窗裡的 ⌘C、⌘V、⌘W、⌘F 要靠這個才能用。
    private func setUpMainMenu() {
        let main = NSMenu()
        let appItem = NSMenuItem(); main.addItem(appItem)
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "結束主控", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu

        let editItem = NSMenuItem(); main.addItem(editItem)
        let edit = NSMenu(title: "編輯")
        edit.addItem(withTitle: "還原", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "剪下", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "拷貝", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "貼上", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "全選", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        let find = NSMenuItem(title: "搜尋", action: #selector(NSResponder.performTextFinderAction(_:)), keyEquivalent: "f")
        find.tag = Int(NSTextFinder.Action.showFindInterface.rawValue)
        edit.addItem(find)
        editItem.submenu = edit

        let winItem = NSMenuItem(); main.addItem(winItem)
        let win = NSMenu(title: "視窗")
        win.addItem(withTitle: "關閉視窗", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        win.addItem(withTitle: "縮到 Dock", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        winItem.submenu = win
        NSApp.mainMenu = main
    }

    // MARK: 主視窗

    private func openWindow() {
        if window == nil {
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1100, height: 650),
                             styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                             backing: .buffered, defer: false)
            w.title = "主控"
            w.contentViewController = NSHostingController(rootView: MainView(vs: ViewState()))
            w.isReleasedWhenClosed = false
            w.setFrameAutosaveName("主控主視窗")
            if !w.setFrameUsingName("主控主視窗") { w.center() }
            window = w
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}

// ZhuKong --login on|off|status：設定開機自動啟動（跟選單裡的開關相同）
if let i = CommandLine.arguments.firstIndex(of: "--login") {
    let arg = i + 1 < CommandLine.arguments.count ? CommandLine.arguments[i + 1] : "status"
    do {
        if arg == "on" { try SMAppService.mainApp.register() }
        if arg == "off" { try SMAppService.mainApp.unregister() }
    } catch { print("失敗：\(error.localizedDescription)"); exit(1) }
    let st = SMAppService.mainApp.status
    print(st == .enabled ? "已開啟" : st == .requiresApproval ? "需要在系統設定核准" : "未開啟")
    exit(0)
}

// 測試用：ZhuKong --dump [--check] 直接印出清單（與更新檢查結果）後結束，不開介面
if CommandLine.arguments.contains("--dump") {
    var items = Inventory.collect()
    if CommandLine.arguments.contains("--check") {
        let o = UpdateCheck.run(items: items)
        for i in items.indices { items[i].latest = o.latest[items[i].id] }
        for (s, n) in o.notes { print("注意[\(s.title)]：\(n)") }
        print("macOS 更新：\(o.macOSUpdates)")
    }
    for it in items.sorted(by: { ($0.source.title, $0.sortName) < ($1.source.title, $1.sortName) }) {
        print([it.source.title, it.name, it.version, it.latest.map { "→ " + $0 } ?? "", it.vendor,
               it.isDependency ? "相依" : "", it.update?.shellLine ?? "-"].joined(separator: " | "))
    }
    // 測試用：--script 只產生更新腳本並印出路徑，不執行
    if CommandLine.arguments.contains("--script") {
        let o = UpdateCheck.run(items: items)
        for i in items.indices { items[i].latest = o.latest[items[i].id] }
        let ups = items.filter { $0.hasUpdate && $0.update != nil }
        if let u = try? Updater.writeScript(for: ups) { print(u.path) }
        exit(0)
    }
    exit(0)
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)   // 只出現在選單列，不佔 Dock
    app.run()
    _ = delegate
}
