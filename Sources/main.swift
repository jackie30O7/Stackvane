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
        a.messageText = items.count == 1 ? L("Update “%@”?", items[0].name) : L("Update these %@ items?", items.count)
        var text = items.prefix(12).map { "• \($0.name): \($0.version) → \($0.latest ?? L("latest"))\($0.isMajorUpdate ? " ⚠️" : "")" }
            .joined(separator: "\n")
        if items.count > 12 { text += "\n" + L("…and %@ more", items.count - 12) }
        if !major.isEmpty { text += "\n\n⚠️ " + L("%@ major updates: these usually bring bigger changes, and a few paid apps (such as Alfred) need a new license for a new major version.", major.count) }
        if items.contains(where: { $0.update?.sudo == true || $0.source == .brewCask }) {
            text += "\n\n🔐 " + L("Some items may ask for your login password.")
        }
        if items.contains(where: { $0.source == .macOS }) { text += "\n\n" + L("macOS updates open Software Update settings.") }
        text += "\n\n" + L("Progress is shown in the ZhuKong window.")
        a.informativeText = text
        a.addButton(withTitle: L("Update"))
        a.addButton(withTitle: L("Cancel"))
        NSApp.activate(ignoringOtherApps: true)
        if a.runModal() == .alertFirstButtonReturn { run(items) }
    }

    /// 開始更新，並打開主視窗看進度
    static func run(_ items: [Item]) {
        AppDelegate.shared.openWindow()
        Runner.shared.start(items)
    }

    /// 清單裡單一項目的「更新」按鈕：一般更新直接開始，大版本更新先確認
    static func updateFromRow(_ item: Item) {
        if item.isMajorUpdate { confirmAndUpdate([item]) } else { run([item]) }
    }

    static func showError(_ title: String, _ error: Error) {
        let a = NSAlert()
        a.messageText = title
        a.informativeText = error.localizedDescription
        a.runModal()
    }
}

@MainActor
enum LoginItem {
    static var isEnabled: Bool { SMAppService.mainApp.status == .enabled }
    static func set(_ on: Bool) {
        do { if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } }
        catch { Actions.showError(L("Could not change launch at login"), error) }
    }
}

@MainActor
enum Relauncher {
    static func relaunch() {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/bin/sh")
        task.arguments = ["-c", "sleep 1; /usr/bin/open \"$0\"", Bundle.main.bundlePath]
        try? task.run()
        NSApp.terminate(nil)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    static private(set) var shared: AppDelegate!
    private var statusItem: NSStatusItem!
    private var window: NSWindow?
    private var settingsWindow: NSWindow?
    private var timer: Timer?
    private var timerHours = -1
    private var language = Prefs.language
    private var bag = Set<AnyCancellable>()
    private let store = Store.shared

    func applicationDidFinishLaunching(_ note: Notification) {
        Self.shared = self
        Localization.apply()
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.imagePosition = .imageOnly
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
        updateIcon()

        // 項目或檢查狀態變了就更新選單列圖示
        store.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] in DispatchQueue.main.async { self?.updateIcon() } }
            .store(in: &bag)
        // 設定變了：重排計時器、換語言、更新圖示
        NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.prefsChanged() }
            .store(in: &bag)

        NSAppleEventManager.shared().setEventHandler(self, andSelector: #selector(handleURL(_:reply:)),
                                                     forEventClass: AEEventClass(kInternetEventClass),
                                                     andEventID: AEEventID(kAEGetURL))
        setUpMainMenu()
        scheduleTimer()
        store.refresh(checkUpdates: Prefs.checkAtLaunch)
    }

    private func prefsChanged() {
        scheduleTimer()
        if Prefs.language != language {
            language = Prefs.language
            Localization.apply()
            setUpMainMenu()
            // 主視窗用新語言重建
            window?.contentViewController = NSHostingController(rootView: MainView(vs: ViewState()))
            window?.title = L("ZhuKong")
            settingsWindow?.title = L("ZhuKong Settings")
        }
        store.objectWillChange.send()
    }

    private func scheduleTimer() {
        let h = Prefs.checkIntervalHours
        guard h != timerHours else { return }
        timerHours = h
        timer?.invalidate()
        timer = nil
        guard h > 0 else { return }
        timer = Timer.scheduledTimer(withTimeInterval: TimeInterval(h) * 3600, repeats: true) { _ in
            Task { @MainActor in Store.shared.refresh(checkUpdates: true) }
        }
    }

    private func updateIcon() {
        let n = store.updateCount
        let state: StatusIcon.State = store.lastChecked == nil || store.checking ? .unknown : (n > 0 ? .updates : .upToDate)
        statusItem.button?.image = StatusIcon.image(state)
        statusItem.button?.title = ""
        statusItem.button?.toolTip = store.checking ? L("ZhuKong: checking for updates…")
            : store.lastChecked == nil ? L("ZhuKong") : (n > 0 ? L("ZhuKong: %@ updates available", n) : L("ZhuKong: everything is up to date"))
    }

    /// zhukong:// 網址：refresh、open、settings、update/<id>，以及測試用的 snapshot。
    @objc private func handleURL(_ event: NSAppleEventDescriptor, reply: NSAppleEventDescriptor) {
        guard let s = event.paramDescriptor(forKeyword: keyDirectObject)?.stringValue,
              let u = URL(string: s), u.scheme == "zhukong" else { return }
        if u.host == "refresh" { store.refresh(checkUpdates: true) }
        if u.host == "open" { openWindow() }
        if u.host == "settings" { openSettings() }
        // zhukong://update/<項目 id>：更新清單裡的一個項目（只限已有更新、不需要密碼的項目）
        if u.host == "update", let it = store.items.first(where: { $0.id == String(u.path.dropFirst()) }),
           it.hasUpdate, it.update?.sudo != true {
            Actions.updateFromRow(it)
        }
        // 測試用：把視窗畫成圖片，存到 ~/Library/Application Support/主控/snapshot.png
        if u.host == "snapshot", let v = (u.path == "/settings" ? settingsWindow : window)?.contentView,
           let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) {
            v.cacheDisplay(in: v.bounds, to: rep)
            try? rep.representation(using: .png, properties: [:])?.write(to: Updater.folder.appendingPathComponent("snapshot.png"))
        }
        // 測試用：把選單列圖示畫成圖片
        if u.host == "snapshot-icon", let b = statusItem.button, let rep = b.bitmapImageRepForCachingDisplay(in: b.bounds) {
            b.cacheDisplay(in: b.bounds, to: rep)
            try? rep.representation(using: .png, properties: [:])?.write(to: Updater.folder.appendingPathComponent("icon.png"))
        }
    }

    // MARK: 選單（每次打開時重建，數字才會是最新的）

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let n = store.updateCount
        let header: String
        if store.loading { header = L("Reading installed apps…") }
        else if store.checking { header = L("Checking for updates…") }
        else if store.lastChecked == nil { header = L("Not checked yet") }
        else { header = n > 0 ? L("%@ updates available", n) : L("Everything is up to date ✓") }
        let h = NSMenuItem(title: header, action: nil, keyEquivalent: "")
        h.isEnabled = false
        menu.addItem(h)
        if let d = store.lastChecked, !store.checking {
            let t = NSMenuItem(title: L("Last checked: %@", d.formatted(date: .omitted, time: .shortened)), action: nil, keyEquivalent: "")
            t.isEnabled = false
            menu.addItem(t)
        }

        // 列出前 10 個可更新的項目，點了就更新那一個
        let ups = store.visibleItems.filter(\.hasUpdate)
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
                add(menu, L("…and %@ more — open ZhuKong to see all", ups.count - 10), #selector(openWindowAction), "")
            }
        }

        menu.addItem(.separator())
        add(menu, L("Open ZhuKong…"), #selector(openWindowAction), "o")
        let all = add(menu, store.updatable.isEmpty ? L("Update All…") : L("Update All (%@)…", store.updatable.count), #selector(updateAll), "u")
        all.isEnabled = !store.updatable.isEmpty
        let chk = add(menu, L("Check for Updates Now"), #selector(checkNow), "r")
        chk.isEnabled = !store.loading && !store.checking
        menu.addItem(.separator())
        add(menu, L("Settings…"), #selector(openSettingsAction), ",")
        add(menu, L("Quit ZhuKong"), #selector(NSApplication.terminate(_:)), "q").target = NSApp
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
    @objc private func openSettingsAction() { openSettings() }

    /// 只放在選單列的 App 沒有標準選單，視窗裡的 ⌘C、⌘V、⌘W、⌘F 要靠這個才能用。
    private func setUpMainMenu() {
        let main = NSMenu()
        let appItem = NSMenuItem(); main.addItem(appItem)
        let appMenu = NSMenu()
        let s = appMenu.addItem(withTitle: L("Settings…"), action: #selector(openSettingsAction), keyEquivalent: ",")
        s.target = self
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: L("Quit ZhuKong"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu

        let editItem = NSMenuItem(); main.addItem(editItem)
        let edit = NSMenu(title: L("Edit"))
        edit.addItem(withTitle: L("Undo"), action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: L("Cut"), action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: L("Copy"), action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: L("Paste"), action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: L("Select All"), action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        let find = NSMenuItem(title: L("Find"), action: #selector(NSResponder.performTextFinderAction(_:)), keyEquivalent: "f")
        find.tag = Int(NSTextFinder.Action.showFindInterface.rawValue)
        edit.addItem(find)
        editItem.submenu = edit

        let winItem = NSMenuItem(); main.addItem(winItem)
        let win = NSMenu(title: L("Window"))
        win.addItem(withTitle: L("Close Window"), action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        win.addItem(withTitle: L("Minimize"), action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        winItem.submenu = win
        NSApp.mainMenu = main
    }

    // MARK: 視窗

    func openWindow() {
        if window == nil {
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1240, height: 760),
                             styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                             backing: .buffered, defer: false)
            w.title = L("ZhuKong")
            w.titleVisibility = .hidden
            w.titlebarAppearsTransparent = true
            w.isMovableByWindowBackground = true
            w.appearance = NSAppearance(named: .darkAqua)
            w.backgroundColor = NSColor(red: 0.035, green: 0.05, blue: 0.09, alpha: 1)
            w.setContentSize(NSSize(width: 1240, height: 760))
            w.contentViewController = NSHostingController(rootView: MainView(vs: ViewState()))
            w.isReleasedWhenClosed = false
            w.setFrameAutosaveName("主控主視窗2")
            if !w.setFrameUsingName("主控主視窗2") { w.center() }
            window = w
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    func openSettings() {
        if settingsWindow == nil {
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 520, height: 560),
                             styleMask: [.titled, .closable], backing: .buffered, defer: false)
            w.title = L("ZhuKong Settings")
            w.contentViewController = NSHostingController(rootView: SettingsView(model: SettingsModel()))
            w.isReleasedWhenClosed = false
            w.center()
            settingsWindow = w
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }
}

// sudo 要密碼時會用 ZhuKong --askpass 叫出密碼視窗（見 Updater.swift）
if CommandLine.arguments.contains("--askpass") {
    MainActor.assumeIsolated { Updater.runAskpass() }
}

// ZhuKong --login on|off|status：設定開機自動啟動（跟設定裡的開關相同）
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

// 測試用：ZhuKong --dump [--check] [--script] 直接印出清單後結束，不開介面
if CommandLine.arguments.contains("--dump") {
    Localization.apply()
    var items = Inventory.collect()
    if CommandLine.arguments.contains("--check") {
        let o = UpdateCheck.run(items: items)
        for i in items.indices { items[i].latest = o.latest[items[i].id] }
        for (s, n) in o.notes { print("注意[\(s.title)]：\(n)") }
        print("macOS 更新：\(o.macOSUpdates)")
    }
    for it in items.sorted(by: { ($0.source.title, $0.sortName) < ($1.source.title, $1.sortName) }) {
        print([it.source.title, it.name, it.version, it.latest.map { "→ " + $0 } ?? "", it.vendor,
               it.isDependency ? "dep" : "", it.update?.shellLine ?? "-"].joined(separator: " | "))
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
