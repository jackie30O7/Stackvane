import AppKit
import Combine
import ServiceManagement
import SwiftUI

/// 更新前的確認對話框。
/// fromPanel：從選單列面板發起的更新，進度留在面板顯示，不打開主視窗。
@MainActor
enum Actions {
    /// 從網頁下載的 App 有新版：打開它的下載頁面；沒有下載頁面就打開 App，讓它自己的更新程式接手
    static func openDownload(_ it: Item) {
        if let d = it.downloadPage, Shell.isWebURL(d), let u = URL(string: d) { NSWorkspace.shared.open(u) }
        else if let p = it.path { NSWorkspace.shared.open(URL(fileURLWithPath: p)) }
    }

    static func confirmAndUpdate(_ items: [Item], fromPanel: Bool = false) {
        // 換大版本要重新買授權的 App：先問要略過還是繼續
        let items = Licenses.review(items)
        guard !items.isEmpty else { if fromPanel { AppDelegate.shared.showPanel() }; return }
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
        if !fromPanel { text += "\n\n" + L("Progress is shown in the Stackvane window.") }
        a.informativeText = text
        a.addButton(withTitle: L("Update"))
        a.addButton(withTitle: L("Cancel"))
        NSApp.activate(ignoringOtherApps: true)
        let ok = a.runModal() == .alertFirstButtonReturn
        if ok { run(items, fromPanel: fromPanel) }
        // 對話框出現時面板會被關掉；從面板發起的就重新打開面板，讓你看到進度
        if fromPanel && ok { AppDelegate.shared.showPanel() }
    }

    /// 開始更新。從主視窗發起時打開主視窗看進度；從面板發起時進度顯示在面板
    static func run(_ items: [Item], fromPanel: Bool = false) {
        if !fromPanel { AppDelegate.shared.openWindow() }
        Runner.shared.start(items)
    }

    /// 單一項目的「更新」：一般更新直接開始，大版本更新先確認
    static func updateFromRow(_ item: Item, fromPanel: Bool = false) {
        if item.isMajorUpdate { confirmAndUpdate([item], fromPanel: fromPanel) } else { run([item], fromPanel: fromPanel) }
    }

    static func alert(_ title: String, _ text: String = "") {
        let a = NSAlert()
        a.messageText = title
        a.informativeText = text
        NSApp.activate(ignoringOtherApps: true)
        a.runModal()
    }

    /// 移除 Homebrew 的項目：先確認沒有別的套件要用，再問一次
    static func canRemove(_ item: Item) -> Bool { Uninstaller.canUninstall(item) || BrewRemoval.item(item) != nil }

    /// App 開解除安裝視窗（列出殘留檔案）；套件直接確認
    static func confirmRemove(_ item: Item) {
        if Uninstaller.canUninstall(item) { AppDelegate.shared?.openUninstall(item); return }
        guard let job = BrewRemoval.item(item) else { return }
        if let p = item.path, NSWorkspace.shared.runningApplications.contains(where: { $0.bundleURL?.path == p }) {
            alert(L("Quit “%@” first, then try again.", item.name)); return
        }
        Task.detached(priority: .userInitiated) {
            let users = BrewRemoval.users(of: item)
            await MainActor.run {
                guard let users else { alert(L("Homebrew check failed: %@", item.name)); return }
                guard users.isEmpty else {
                    let more = users.count > 8 ? "\n" + L("…and %@ more", users.count - 8) : ""
                    alert(L("“%@” can't be removed because these still use it:", item.name), users.prefix(8).joined(separator: "\n") + more); return
                }
                let a = NSAlert()
                a.alertStyle = .warning
                a.messageText = L("Remove “%@”?", item.name)
                a.informativeText = "\(item.source.title) · \(item.version)" + (item.source == .brewCask ? "\n\n" + L("Its settings and data are kept.") : "")
                a.addButton(withTitle: L("Remove"))
                a.addButton(withTitle: L("Cancel"))
                a.buttons[0].hasDestructiveAction = true
                a.buttons[0].keyEquivalent = ""
                a.buttons[1].keyEquivalent = "\r"
                NSApp.activate(ignoringOtherApps: true)
                if a.runModal() == .alertFirstButtonReturn { Runner.shared.start([job]) }
            }
        }
    }

    /// 安裝前確認。Homebrew 從 App 裡執行時不會自己問；第三方 tap 用完整名稱安裝就等於信任它
    static func confirmInstall(_ p: BrewPackage) {
        let a = NSAlert()
        a.messageText = L("Install “%@”?", p.title)
        var t = [p.fullName, p.desc, p.homepage ?? ""].filter { !$0.isEmpty }.joined(separator: "\n")
        if let h = p.url.flatMap({ URL(string: $0)?.host }) { t += "\n" + L("Downloads from: %@", h) }
        if p.tap == nil {
            a.addButton(withTitle: L("Install"))
            a.addButton(withTitle: L("Cancel"))
        } else {
            a.alertStyle = .warning
            t += "\n\n" + L("This comes from the author's own tap, not from Homebrew. Installing it runs code written by the author with your account's access. Only this item will be trusted, not the whole tap.")
            a.addButton(withTitle: L("Trust and Install"))
            a.addButton(withTitle: L("Cancel"))
            a.addButton(withTitle: L("View Source"))
            a.buttons[0].keyEquivalent = ""
            a.buttons[1].keyEquivalent = "\r"
        }
        a.informativeText = t
        NSApp.activate(ignoringOtherApps: true)
        switch a.runModal() {
        case .alertFirstButtonReturn: Runner.shared.start([p.installItem])
        case .alertThirdButtonReturn: if let s = p.sourcePage, let u = URL(string: s) { NSWorkspace.shared.open(u) }
        default: break
        }
    }

    /// App Store 的免費 App：說明要登入和輸入密碼
    static func confirmInstall(_ p: StoreApp) {
        guard let it = p.installItem else { return }
        let a = NSAlert()
        a.messageText = L("Install “%@”?", p.name)
        a.informativeText = ["App Store · " + p.priceText, p.seller].filter { !$0.isEmpty }.joined(separator: "\n")
            + "\n\n" + L("You need to be signed in to the App Store. macOS needs your login password to install.") + " " + L("Apple may ask for Touch ID or your Apple Account password. That window can be hidden behind others.")
        a.addButton(withTitle: L("Install"))
        a.addButton(withTitle: L("Cancel"))
        NSApp.activate(ignoringOtherApps: true)
        if a.runModal() == .alertFirstButtonReturn { Runner.shared.start([it]) }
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

/// 主視窗：按 Esc 時先交給 onEscape（清除搜尋）
final class MainWindow: NSWindow {
    var onEscape: (() -> Bool)?
    override func cancelOperation(_ sender: Any?) {
        if onEscape?() != true { super.cancelOperation(sender) }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    static private(set) var shared: AppDelegate!
    private var statusItem: NSStatusItem!
    private var panel: PanelController!
    private var clickMonitor: Any?
    private var window: NSWindow?
    private var settingsWindow: NSWindow?
    private let settingsModel = SettingsModel()
    private var permissionsWindow: NSWindow?
    private var installWindow: NSWindow?
    private let installModel = InstallModel()
    private var uninstallWindow: NSWindow?
    private var uninstallModel: UninstallModel?
    private var resumed = Set<String>()     // 這次打開後已經接續過的
    let permissionsModel = PermissionsModel()
    let viewState = ViewState()
    private var timer: Timer?
    private var timerHours = -1
    private var language = Prefs.language
    private var bag = Set<AnyCancellable>()
    private let store = Store.shared

    func applicationDidFinishLaunching(_ note: Notification) {
        // 換風格時，視窗的深淺色外觀和底色跟著換（SwiftUI 的內容由 .themed() 重畫）
        NotificationCenter.default.addObserver(forName: .styleDidChange, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                for w in [self?.window, self?.permissionsWindow, self?.installWindow, self?.uninstallWindow].compactMap({ $0 }) {
                    w.appearance = Theme.palette.appearance
                    w.backgroundColor = Theme.windowBackground
                }
                self?.panel.applyStyle()
            }
        }
        Self.shared = self
        Localization.apply()
        Notifier.shared.setUp()
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.imagePosition = .imageOnly
        statusItem.button?.target = self
        statusItem.button?.action = #selector(togglePanel)
        panel = PanelController(button: statusItem.button)
        updateIcon()

        // 視窗全部關掉時，回到只在選單列（不佔 Dock、⌘Tab）
        NotificationCenter.default.publisher(for: NSWindow.willCloseNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in DispatchQueue.main.async { self?.updateActivationPolicy() } }
            .store(in: &bag)

        // 更新開始或結束時也要換燈號
        Runner.shared.$running
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in DispatchQueue.main.async { self?.updateIcon() } }
            .store(in: &bag)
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
        // 主視窗：↑ ↓ 選擇項目、Return 更新選到的項目（游標在搜尋框裡也可以）
        NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .rightMouseDown]) { [weak self] e in
            guard let self, let w = self.window, e.window === w else { return e }
            // 右鍵：先選取滑鼠下的那一列，再交給右鍵選單
            if e.type == .rightMouseDown {
                if let h = self.viewState.hovered, !self.viewState.picks.contains(h) { self.viewState.selected = h }
                return e
            }
            // 注音等輸入法正在選字時，方向鍵和 Return 交給輸入法
            if let tv = w.firstResponder as? NSTextView, tv.hasMarkedText() { return e }
            if !e.modifierFlags.intersection([.command, .option, .control]).isEmpty { return e }
            switch e.keyCode {
            case 125: self.viewState.move(1); return nil            // ↓
            case 126: self.viewState.move(-1); return nil           // ↑
            case 36, 76: return self.viewState.activate() ? nil : e // Return、數字鍵盤 Enter
            default: return e
            }
        }
        setUpMainMenu()
        scheduleTimer()
        store.refresh(checkUpdates: Prefs.checkAtLaunch)
        // 還沒裝進「應用程式」：先說明怎麼安裝，權限精靈等裝好再開（權限要給裝好的那一份）
        if InstallPlace.isTemporary(Bundle.main.bundlePath) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { InstallPlace.explain() }
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
            self?.setUpPermissions()
            self?.resumeUninstall()
        }
    }

    /// 第一次啟動（或新版多了權限）時，自動引導打開所有用得到的權限。
    /// 打開權限時 macOS 可能要求重新打開 Stackvane：沒做完就從那一步繼續
    private func setUpPermissions() {
        let d = UserDefaults.standard, now = 2
        let unfinished = permissionsModel.savedStep != nil
        guard unfinished || d.integer(forKey: "permissionsSetup") < now else { return }
        d.set(now, forKey: "permissionsSetup")
        openPermissions()
        permissionsModel.guide()
    }

    /// 接續中斷的解除安裝
    private func resumeUninstall() {
        for p in PendingUninstall.all() where !resumed.contains(p.path) {
            resumed.insert(p.path)
            let next = p.next()
            guard next != .drop, let item = p.item else { PendingUninstall.drop(p.path); continue }
            guard next == .review else { openUninstall(item, pending: p); return }
            // 要先有完整的清單，才知道哪些檔案是別的 App 也在用的
            Task { @MainActor in
                for _ in 0..<240 where store.loading || store.items.isEmpty { try? await Task.sleep(nanoseconds: 500_000_000) }
                if !store.loading, let now = store.items.first(where: { $0.path == p.path }) { openUninstall(now, pending: p) }
            }
            return
        }
    }

    /// 已經在執行時又點了一次 App（Finder、Launchpad、Spotlight、Dock）：打開主視窗。
    /// 選單列圖示被瀏海或其他圖示擋住時，這是唯一打得開的方法
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        if !hasVisibleWindows || window?.isMiniaturized == true { openWindow() }
        return true
    }

    /// 更新到一半要結束：先提醒，避免留下裝到一半的 App
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard Runner.shared.running else { return .terminateNow }
        let a = NSAlert()
        a.alertStyle = .warning
        a.messageText = L("Updates are still running")
        a.informativeText = L("Quitting now can leave an app half installed.")
        a.addButton(withTitle: L("Keep Updating"))
        a.addButton(withTitle: L("Quit Anyway"))
        NSApp.activate(ignoringOtherApps: true)
        return a.runModal() == .alertFirstButtonReturn ? .terminateCancel : .terminateNow
    }

    func prefsChanged() {
        scheduleTimer()
        settingsModel.syncNotify()
        if Prefs.language != language {
            language = Prefs.language
            Localization.apply()
            setUpMainMenu()
            // 主視窗用新語言重建
            window?.contentViewController = NSHostingController(rootView: MainView(vs: viewState))
            window?.title = L("Stackvane")
            settingsWindow?.title = L("Stackvane Settings")
            permissionsWindow?.title = L("Stackvane Permissions")
            installWindow?.title = L("Install Software")
            // 項目裡的說明（例如「由 Homebrew 管理」）是讀清單時翻好的：重讀一次才會換成新語言
            store.refresh(checkUpdates: false)
        }
        // 正在看的來源被隱藏了：回到「全部」，不要停在空白的清單
        if case .source(let s) = viewState.filter, Prefs.hiddenSources.contains(s) { viewState.filter = .all }
        store.objectWillChange.send()
    }

    private func scheduleTimer() {
        let h = Prefs.checkIntervalHours
        guard h != timerHours else { return }
        timerHours = h
        timer?.invalidate()
        timer = nil
        guard h > 0 else { return }
        // Timer 在 Mac 睡眠時會停住，所以每 10 分鐘用時鐘時間看一次是不是該檢查了
        timer = Timer.scheduledTimer(withTimeInterval: 600, repeats: true) { _ in
            Task { @MainActor in
                let s = Store.shared
                guard Age.due(s.lastAttempt, TimeInterval(h) * 3600), !Runner.shared.running else { return }
                Log.info("scheduled check")
                s.refresh(checkUpdates: true)
            }
        }
        timer?.tolerance = 60
    }

    private var lastIconState: StatusIcon.State?
    private func updateIcon() {
        let n = store.updateCount
        let r = Runner.shared
        let state: StatusIcon.State = r.running ? .updating
            : store.checking ? .unknown : n > 0 ? .updates : (store.confirmedUpToDate ? .upToDate : .unknown)
        if state != lastIconState { Log.info("status icon: \(state)"); lastIconState = state }
        statusItem.button?.image = StatusIcon.image(state)
        statusItem.button?.title = ""
        statusItem.button?.toolTip = r.running ? L("Stackvane: updating %@ of %@ (%@%%)", min(r.completedCount + 1, r.jobs.count), r.jobs.count, Int(r.overall * 100))
            : store.checking ? L("Stackvane: checking for updates…")
            : n > 0 ? L("Stackvane: %@ updates available", n)
            : store.confirmedUpToDate ? L("Stackvane: everything is up to date") : "Stackvane: " + store.statusText
    }

    /// stackvane:// 網址：refresh、open、settings、update/<id>，以及測試用的 snapshot。
    @objc private func handleURL(_ event: NSAppleEventDescriptor, reply: NSAppleEventDescriptor) {
        guard let s = event.paramDescriptor(forKeyword: keyDirectObject)?.stringValue,
              let u = URL(string: s), u.scheme == "stackvane" else { return }
        // 測試用的網址（截圖、換風格、直接更新、填搜尋字）只在 defaults write local.stackvane testHooks -bool true 時有效
        let test = UserDefaults.standard.bool(forKey: "testHooks")
        if !test, ["style", "test-failures", "update", "snapshot", "snapshot-icon"].contains(u.host ?? "") { return }
        if test, u.host == "network" { store.networkChanged(u.path != "/off") }   // 測試用：stackvane://network/off 假裝沒網路
        if u.host == "refresh" { store.refresh(checkUpdates: true, manual: true) }
        if u.host == "open" {
            openWindow()
            // 測試用：stackvane://open?q=brother 直接填入搜尋文字
            if test, let q = URLComponents(url: u, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "q" })?.value {
                viewState.search = q
            }
        }
        if u.host == "settings" { openSettings() }
        if u.host == "install" {
            openInstall(byAuthor: u.path == "/author")
            // 測試用：stackvane://install?q=note
            if let q = URLComponents(url: u, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "q" })?.value { installModel.text = q }
        }
        if u.host == "help" { DocWindow.showHelp() }
        if u.host == "style", let s = UIStyle(rawValue: String(u.path.dropFirst())) { StyleStore.shared.current = s }   // 測試用：stackvane://style/obsidian
        if u.host == "changelog" { DocWindow.showChangelog() }
        if u.host == "permissions" { openPermissions() }
        if u.host == "test-failures" { Runner.shared.injectTestFailures(Array(store.updatable.prefix(2))) }
        // stackvane://update/<項目 id>：更新清單裡的一個項目（只限已有更新、不需要密碼的項目）
        if u.host == "update", let it = store.items.first(where: { $0.id == String(u.path.dropFirst()) }),
           it.hasUpdate, it.update?.sudo != true {
            Actions.updateFromRow(it)
        }
        // 測試用：把視窗畫成圖片，存到 ~/Library/Application Support/Stackvane/snapshot.png
        if u.host == "snapshot", u.path == "/panel" {
            if !panel.isShown { panel.show() }
            if let q = URLComponents(url: u, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "q" })?.value {
                PanelState.shared.query = q   // 測試用：stackvane://snapshot/panel?q=brother
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
                guard let v = self?.panel.contentView,
                      let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds) else { return }
                v.cacheDisplay(in: v.bounds, to: rep)
                try? rep.representation(using: .png, properties: [:])?.write(to: Updater.folder.appendingPathComponent("snapshot.png"))
            }
            return
        }
        if u.host == "snapshot", let v = (u.path == "/settings" ? settingsWindow : u.path == "/permissions" ? permissionsWindow : u.path == "/key" ? NSApp.keyWindow : window)?.contentView,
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

    // MARK: 選單列面板

    @objc private func togglePanel() { panel.toggle() }
    func showPanel() { if !panel.isShown { panel.show() } }

    @objc private func openWindowAction() { openWindow() }
    @objc private func openSettingsAction() { openSettings() }
    @objc private func openInstallAction() { openInstall() }
    @objc private func openPermissionsAction() { openPermissions() }

    /// 有視窗開著時當一般 App（出現在 ⌘Tab 和 Dock），全部關掉就回到只在選單列。
    func updateActivationPolicy() {
        let open = ([window, settingsWindow, permissionsWindow, installWindow, uninstallWindow].compactMap { $0 } + DocWindow.all).contains { $0.isVisible || $0.isMiniaturized }
        let want: NSApplication.ActivationPolicy = open ? .regular : .accessory
        if NSApp.activationPolicy() != want {
            NSApp.setActivationPolicy(want)
            if open { NSApp.activate(ignoringOtherApps: true) }
        }
    }

    /// 只放在選單列的 App 沒有標準選單，視窗裡的 ⌘C、⌘V、⌘W、⌘F 要靠這個才能用。
    private func setUpMainMenu() {
        let main = NSMenu()
        let appItem = NSMenuItem(); main.addItem(appItem)
        let appMenu = NSMenu()
        let s = appMenu.addItem(withTitle: L("Settings…"), action: #selector(openSettingsAction), keyEquivalent: ",")
        s.target = self
        appMenu.addItem(withTitle: L("Install Software") + "…", action: #selector(openInstallAction), keyEquivalent: "n").target = self
        appMenu.addItem(withTitle: L("Permissions…"), action: #selector(openPermissionsAction), keyEquivalent: "").target = self
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: L("Quit Stackvane"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu

        let editItem = NSMenuItem(); main.addItem(editItem)
        let edit = NSMenu(title: L("Edit"))
        edit.addItem(withTitle: L("Undo"), action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: L("Cut"), action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: L("Copy"), action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: L("Paste"), action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: L("Select All"), action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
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
            let w = MainWindow(contentRect: NSRect(x: 0, y: 0, width: 1240, height: 760),
                             styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                             backing: .buffered, defer: false)
            w.title = L("Stackvane")
            w.titleVisibility = .hidden
            w.titlebarAppearsTransparent = true
            w.isMovableByWindowBackground = true
            w.appearance = Theme.palette.appearance
            w.backgroundColor = Theme.windowBackground
            w.setContentSize(NSSize(width: 1240, height: 760))
            w.contentViewController = NSHostingController(rootView: MainView(vs: viewState))
            w.isReleasedWhenClosed = false
            // Esc：先取消選取；沒有選取時清除搜尋（游標在搜尋框裡也一樣）
            w.onEscape = { [weak self] in
                guard let self else { return false }
                if self.viewState.selected != nil { self.viewState.selected = nil; return true }
                guard !self.viewState.search.isEmpty else { return false }
                self.viewState.search = ""
                return true
            }
            w.setFrameAutosaveName("Stackvane Main")
            if !w.setFrameUsingName("Stackvane Main") { w.center() }
            window = w
        }
        window?.makeKeyAndOrderFront(nil)
        updateActivationPolicy()
        NSApp.activate(ignoringOtherApps: true)
    }

    /// 用 Homebrew 安裝軟體
    func openUninstall(_ item: Item, pending: PendingUninstall? = nil) {
        guard let path = item.path else { return }
        if uninstallWindow == nil {
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 620, height: 560),
                             styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
            w.appearance = Theme.palette.appearance
            w.backgroundColor = Theme.windowBackground
            w.isReleasedWhenClosed = false
            uninstallWindow = w
            NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: w, queue: .main) { [weak self] _ in
                Task { @MainActor in
                    self?.uninstallModel?.closed()
                    self?.uninstallModel = nil
                    self?.uninstallWindow?.contentViewController = nil
                    self?.updateActivationPolicy()
                    self?.resumeUninstall()
                }
            }
        }
        guard let w = uninstallWindow else { return }
        uninstallModel?.closed()
        let model = UninstallModel(item: item, path: path, pending: pending)
        uninstallModel = model
        resumed.insert(path)
        w.title = L("Uninstall “%@”", item.name)
        // 放進內容時視窗會先縮小再放大，位置會跑掉：已經開著就留在原位，不然放到螢幕中央
        let old = w.isVisible ? w.frame : nil
        w.contentViewController = NSHostingController(rootView: UninstallView(model: model, close: { [weak w] in w?.close() }))
        w.setContentSize(NSSize(width: 620, height: 560))
        if let old { w.setFrame(old, display: true) } else { w.centerOnScreen() }
        w.makeKeyAndOrderFront(nil)
        updateActivationPolicy()
        NSApp.activate(ignoringOtherApps: true)
        model.begin()
    }

    func openInstall(byAuthor: Bool = false) {
        if installWindow == nil {
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 640, height: 560),
                             styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
            w.title = L("Install Software")
            w.appearance = Theme.palette.appearance
            w.backgroundColor = Theme.windowBackground
            w.contentViewController = NSHostingController(rootView: InstallView(model: installModel))
            w.setContentSize(NSSize(width: 640, height: 560))
            w.isReleasedWhenClosed = false
            w.centerOnScreen()
            installWindow = w
            NotificationCenter.default.publisher(for: NSWindow.willCloseNotification, object: w)
                .sink { [weak self] _ in self?.installModel.close() }
                .store(in: &bag)
        }
        if byAuthor { installModel.text = "" }
        installModel.open()
        installWindow?.makeKeyAndOrderFront(nil)
        updateActivationPolicy()
        NSApp.activate(ignoringOtherApps: true)
    }

    /// 權限精靈
    func openPermissions() {
        if permissionsWindow == nil {
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 600, height: 560),
                             styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
            w.title = L("Stackvane Permissions")
            w.titlebarAppearsTransparent = true
            w.titleVisibility = .hidden
            w.appearance = Theme.palette.appearance
            w.backgroundColor = Theme.windowBackground
            w.contentViewController = NSHostingController(rootView: PermissionsView(model: permissionsModel, done: { [weak w] in w?.performClose(nil) }))
            w.isReleasedWhenClosed = false
            permissionsWindow = w
            NotificationCenter.default.publisher(for: NSWindow.willCloseNotification, object: w)
                .sink { [weak self] _ in self?.permissionsModel.stop(); self?.permissionsModel.endGuide() }
                .store(in: &bag)
        }
        permissionsModel.start()
        if let w = permissionsWindow {
            // 先依內容算出視窗大小，否則第一次打開時大小還是 0，會算錯位置
            if let fit = w.contentViewController?.view.fittingSize, fit.width > 0, fit.height > 0 { w.setContentSize(fit) }
            w.centerOnScreen()
            w.makeKeyAndOrderFront(nil)
        }
        updateActivationPolicy()
        NSApp.activate(ignoringOtherApps: true)
    }

    func openSettings() {
        if settingsWindow == nil {
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 520, height: 560),
                             styleMask: [.titled, .closable], backing: .buffered, defer: false)
            w.title = L("Stackvane Settings")
            w.contentViewController = NSHostingController(rootView: SettingsView(model: settingsModel))
            if let fit = w.contentViewController?.view.fittingSize, fit.width > 0, fit.height > 0 { w.setContentSize(fit) }
            w.isReleasedWhenClosed = false
            w.centerOnScreen()
            settingsWindow = w
        }
        settingsModel.reload()
        settingsWindow?.makeKeyAndOrderFront(nil)
        updateActivationPolicy()
        NSApp.activate(ignoringOtherApps: true)
    }
}

extension NSWindow {
    /// 放在螢幕正中央（系統的 center() 會偏上）；用滑鼠所在的螢幕。視窗大小要先設好
    func centerOnScreen() {
        let mouse = NSEvent.mouseLocation
        guard let vis = (NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main)?.visibleFrame else { return center() }
        setFrameOrigin(NSPoint(x: (vis.midX - frame.width / 2).rounded(), y: (vis.midY - frame.height / 2).rounded()))
    }
}

// 終端機指令「stackvane」（Contents/Resources/stackvane）。要放在最前面：後面的文字是使用者輸入的
if CommandLine.arguments.count > 1, CommandLine.arguments[1] == "--cli" { exit(CLI.run(Array(CommandLine.arguments.dropFirst(2)))) }

// sudo 要密碼時會用 Stackvane --askpass 叫出密碼視窗（見 Updater.swift）
if CommandLine.arguments.contains("--askpass") {
    MainActor.assumeIsolated { Updater.runAskpass() }
}

// Stackvane --uninstall <計畫檔>：更新佇列用來解除安裝 App（見 Uninstaller.swift）
if let i = CommandLine.arguments.firstIndex(of: "--uninstall"), i + 1 < CommandLine.arguments.count {
    guard let d = FileManager.default.contents(atPath: CommandLine.arguments[i + 1]), let plan = try? JSONDecoder().decode(Uninstaller.Plan.self, from: d) else { print("error: bad plan"); exit(2) }
    exit(Uninstaller.perform(plan))
}

// Stackvane --put-back <紀錄編號>：把解除安裝的東西從垃圾桶放回去（見 PutBack.swift）
if let i = CommandLine.arguments.firstIndex(of: "--put-back"), i + 1 < CommandLine.arguments.count { exit(Uninstaller.putBack(CommandLine.arguments[i + 1])) }

// 測試用：Stackvane --leftovers <App 路徑> [cask 名稱]，列出找到的殘留檔案（只讀取）
if let i = CommandLine.arguments.firstIndex(of: "--leftovers"), i + 1 < CommandLine.arguments.count {
    let a = Array(CommandLine.arguments[(i + 1)...])
    let token = a.count > 1 ? a[1] : CaskIndex.lookup(appPath: a[0], bundleID: nil)?.token
    for f in Uninstaller.scan(path: a[0], installed: Inventory.collect(sync: false), token: token) { print("\(f.reason)\(f.data == .none ? "" : f.keep ? "+keep" : "+unchecked")\t\(f.why)\t\(f.path)") }
    exit(0)
}

// Stackvane --login on|off|status：設定開機自動啟動（跟設定裡的開關相同）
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

// 測試用：Stackvane --dump [--check] [--script] 直接印出清單後結束，不開介面
// 測試用：Stackvane --diagnose < 輸出.txt，印出判斷的失敗原因
if CommandLine.arguments.contains("--diagnose") {
    Localization.apply()
    let lines = (String(data: FileHandle.standardInput.readDataToEndOfFile(), encoding: .utf8) ?? "").components(separatedBy: "\n")
    print(MainActor.assumeIsolated { Runner.Failure.diagnose(lines).text })
    exit(0)
}
// 測試用：Stackvane --recipes [--sync]，查每一份社群食譜的最新版本
if CommandLine.arguments.contains("--recipes") {
    if CommandLine.arguments.contains("--sync") { print("同步：\(RecipeSync.syncIfNeeded(force: true) ? "有變動" : "沒有變動")") }
    let all = RecipeSync.all()
    let unique = Dictionary(all.values.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a }).values.sorted { $0.id < $1.id }
    var ok = 0
    let lock = NSLock()
    var lines: [String] = []
    DispatchQueue.concurrentPerform(iterations: unique.count) { i in
        let r = unique[i], v = RecipeEngine.latest(r, installed: "0")
        lock.lock(); if v != nil { ok += 1 }; lines.append("\(r.type)\t\(r.id)\t\(v ?? "查不到")"); lock.unlock()
    }
    for l in lines.sorted() { print(l) }
    print("能讀的食譜 \(unique.count) 份，查到版本 \(ok) 份；狀態：\(RecipeSync.state.map { "\($0.count) 份，\($0.synced)" } ?? "還沒同步")")
    exit(0)
}

// 測試用：Stackvane --feed <App 路徑>…，印出找到的更新來源和最新版本
if let i = CommandLine.arguments.firstIndex(of: "--feed") {
    for p in CommandLine.arguments[(i + 1)...] {
        if p.hasPrefix("json:"), let h = p.lastIndex(of: "#") {     // json:<網址>#<欄位路徑>
            let u = String(p[p.index(p.startIndex, offsetBy: 5)..<h]), k = String(p[p.index(after: h)...])
            print("\(p) → \(AppFeeds.latest(.json(url: u, key: k), installed: "0") ?? "查不到")"); continue
        }
        let plist = NSDictionary(contentsOfFile: p + "/Contents/Info.plist") as? [String: Any]
        let ver = plist?["CFBundleShortVersionString"] as? String ?? "—"
        guard let f = AppFeeds.feed(bundleID: plist?["CFBundleIdentifier"] as? String, appPath: p, plist: plist) else {
            print("\(p) → 找不到更新來源"); continue
        }
        print("\(p)（\(ver)，Team ID \(Signing.teamID(of: p) ?? "—")）→ \(f.0) → \(AppFeeds.latest(f.0, installed: ver, build: UpdateCheck.build(of: p)) ?? "查不到")")
    }
    exit(0)
}

#if DEBUG
// 自動測試（Tests/run.sh）；正式版不會編進去
if let i = CommandLine.arguments.firstIndex(of: "--self-test") { SelfTest.run(CommandLine.arguments[(i + 1)...].first ?? "logic") }
#endif

// 測試用：Stackvane --vercmp <新> <舊>…，印出前者是不是比較新
if let i = CommandLine.arguments.firstIndex(of: "--vercmp") {
    let a = Array(CommandLine.arguments[(i + 1)...])
    for j in stride(from: 0, to: a.count - 1, by: 2) { print("\(a[j]) > \(a[j + 1]) : \(Version.newer(a[j], than: a[j + 1]))") }
    exit(0)
}

// 測試用：Stackvane --repo <git remote 網址>…，印出判斷的平台和最新 Release
if let i = CommandLine.arguments.firstIndex(of: "--repo") {
    for u in CommandLine.arguments[(i + 1)...] {
        if u.hasPrefix("tag:") { print("\(u.dropFirst(4)) → \(CodeRepo.cleanTag(String(u.dropFirst(4))))"); continue }
        guard let r = CodeRepo.parse(remote: u) else { print("\(u) → 無法解析"); continue }
        print("\(u) → \(r.kind.rawValue) \(r.host) \(r.path) → \(r.latest())")
    }
    exit(0)
}

if CommandLine.arguments.contains("--dump") {
    Localization.apply()
    var items = Inventory.collect()
    if CommandLine.arguments.contains("--check") {
        let o = UpdateCheck.run(items: items)
        for i in items.indices { items[i].latest = o.latest[items[i].id] }
        for (s, n) in o.notes { print("注意[\(s.title)]：\(n)") }
        print("macOS 更新：\(o.macOSUpdates)")
    }
    // --auto：只列出「自動更新」會挑的項目，不更新（測試用；不會改設定）
    if CommandLine.arguments.contains("--auto") {
        let all = items
        MainActor.assumeIsolated {
            let ups = Skips.apply(all).filter(\.hasUpdate)
            let picked = AutoUpdate.candidates(ups, force: true)
            let ids = Set(picked.map(\.id))
            for it in picked { print("自動更新會挑：\(it.source.title) | \(it.name) | \(it.version) → \(it.latest ?? "")") }
            for it in ups where !ids.contains(it.id) {
                print("不自動更新：\(it.source.title) | \(it.name) | \(it.version) → \(it.latest ?? "")\(it.isMajorUpdate ? "（大版本）" : "")\(it.update?.sudo == true ? "（要密碼）" : "")")
            }
        }
        exit(0)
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
