import AppKit
import ServiceManagement
import SwiftUI
import UserNotifications

/// Stackvane 需要的權限，以及怎麼檢查。（做法參考 Hopsheet 的權限精靈）
/// 依照「Stackvane 有多依賴它」由上到下排列：
/// 1. App 管理（必要）：沒有它就不能替換 App
/// 2. 完全取用磁碟：解除安裝時要移走其他 App 的資料
/// 3. 自動化（需要時）：有些 App 要先結束才能替換，brew 用 AppleScript 叫它結束
/// 4. 通知、5. 開機時自動啟動（選用）
/// 6. 管理員密碼：不是系統權限，選擇每次詢問或存在鑰匙圈
enum Permissions {
    enum State: Equatable { case checking, granted, denied, notNeeded, unknown }

    /// 「App 管理」：brew 更新 Homebrew App 時要換掉「應用程式」資料夾裡的 App，
    /// macOS 只允許有這個權限的 App 這麼做（否則會出現 Operation not permitted）。
    ///
    /// 用 macOS 權限系統（TCC）的 TCCAccessPreflight 直接問「Stackvane 自己有沒有這個權限」：
    /// 只讀不寫，跟系統設定裡的開關一致。這是沒有公開文件的系統函式，所以用 dlopen 動態載入，
    /// 找不到時才退回看最近的更新結果。
    /// （不能用「試著寫進某個 App」來測：成功一次後 macOS 會把 Stackvane 記進那個 App 的
    /// 允許清單 com.apple.macl，之後關掉權限也照樣寫得進去，結果會不準。）
    static let blockedKey = "appManagementBlocked"

    static func appManagement(items: [Item]) -> State {
        switch tccPreflight("kTCCServiceSystemPolicyAppBundles") {
        case 0: return .granted
        case 1, 2: return .denied          // 1 = 已拒絕，2 = 還沒問過（系統設定裡是關的）
        default:
            guard items.contains(where: { $0.source == .brewCask }) else { return .notNeeded }
            return UserDefaults.standard.bool(forKey: blockedKey) ? .denied : .unknown
        }
    }

    private typealias Preflight = @convention(c) (CFString, CFDictionary?) -> Int32
    nonisolated(unsafe) private static let preflight: Preflight? = {
        guard let h = dlopen("/System/Library/PrivateFrameworks/TCC.framework/TCC", RTLD_NOW),
              let f = dlsym(h, "TCCAccessPreflight") else { return nil }
        return unsafeBitCast(f, to: Preflight.self)
    }()

    /// 回傳 0 = 允許、1 = 拒絕、2 = 未決定；nil = 這台 Mac 沒有這個函式
    static func tccPreflight(_ service: String) -> Int32? { preflight?(service as CFString, nil) }

    /// Runner 每更新完一個 Homebrew App 就呼叫一次
    static func record(caskUpdateSucceeded: Bool, blockedByAppManagement: Bool) {
        if blockedByAppManagement { UserDefaults.standard.set(true, forKey: blockedKey) }
        else if caskUpdateSucceeded { UserDefaults.standard.removeObject(forKey: blockedKey) }
    }

    /// 「自動化」：Homebrew 更新某些 App 前會用 AppleScript 叫它結束（cask 的 uninstall quit），
    /// 這需要 Stackvane 有權控制那個 App。權限是「一個 App 一個」，而且只能查正在執行的 App。
    struct AutomationReport: Equatable {
        var granted: [String] = []     // 已允許
        var denied: [String] = []      // 被拒絕（系統設定裡關著）
        var notAsked: [String] = []    // 還沒問過（系統設定的清單裡還沒有 Stackvane）
        var notAskedIDs: [String] = []
    }

    /// 更新前需要被結束的 App（bundle ID），從 brew info 讀出來，讀一次就記住
    nonisolated(unsafe) private static var quitTargets: [String]?
    static func loadQuitTargets() -> [String] {
        if let q = quitTargets { return q }
        let r = Shell.run("brew", ["info", "--cask", "--json=v2", "--installed"], timeout: 120)
        var ids: [String] = []
        if let d = r.out.data(using: .utf8), let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
           let casks = j["casks"] as? [[String: Any]] {
            for c in casks {
                for a in (c["artifacts"] as? [Any]) ?? [] {
                    guard let a = a as? [String: Any], let un = a["uninstall"] as? [Any] else { continue }
                    for u in un {
                        guard let u = u as? [String: Any], let q = u["quit"] else { continue }
                        if let s = q as? String { ids.append(s) } else if let l = q as? [String] { ids += l }
                    }
                }
            }
        }
        if r.ok { quitTargets = Array(Set(ids)) }   // 沒查成功就不記住，下次再查
        return Array(Set(ids))
    }

    /// 重新打開權限精靈時重讀：中間可能裝了新的 App
    static func forgetQuitTargets() {
        quitTargets = nil
        lock.lock(); unresponsive.removeAll(); lock.unlock()   // 當時只是剛好在忙的 App，再問一次
    }

    /// 不會跳出詢問視窗。有些 App（例如 Thunderbird）不回應查詢，每個最多等 1.5 秒，沒回應的這次就不再問。
    static func automationReport() -> AutomationReport {
        let running = Dictionary(NSWorkspace.shared.runningApplications.compactMap { a in a.bundleIdentifier.map { ($0, a) } },
                                 uniquingKeysWith: { a, _ in a })
        var r = AutomationReport()
        // 同一個 App 可能有好幾個 bundle ID（例如 Docker 裡面還包著 Docker Desktop），
        // 依最外層的 .app 只算一次，名稱也用最外層的
        var seen = Set<String>()
        for id in loadQuitTargets().sorted() {
            guard let app = running[id], !isUnresponsive(id) else { continue }
            var outer = app.bundleURL?.path ?? id
            if let r = outer.range(of: ".app/") { outer = String(outer[..<r.lowerBound]) + ".app" }
            guard !seen.contains(outer), let st = query(id, ask: false) else { continue }
            seen.insert(outer)
            let name = outer.hasSuffix(".app") ? FileManager.default.displayName(atPath: outer).replacingOccurrences(of: ".app", with: "") : (app.localizedName ?? id)
            switch st {
            case noErr: r.granted.append(name)
            case OSStatus(errAEEventNotPermitted): r.denied.append(name)
            case OSStatus(errAEEventWouldRequireUserConsent): r.notAsked.append(name); r.notAskedIDs.append(id)
            default: break
            }
        }
        r.granted.sort(); r.denied.sort(); r.notAsked.sort()
        return r
    }

    /// 「允許…」：對還沒問過的 App 逐一讓 macOS 跳出詢問（會等你回答，最多 2 分鐘一個）
    static func requestAutomation(_ ids: [String]) {
        for id in ids where !isUnresponsive(id) { _ = query(id, ask: true, wait: 120) }
    }

    private static let lock = NSLock()
    nonisolated(unsafe) private static var unresponsive = Set<String>()
    private static func isUnresponsive(_ id: String) -> Bool { lock.lock(); defer { lock.unlock() }; return unresponsive.contains(id) }

    private static func query(_ id: String, ask: Bool, wait: Double = 1.5) -> OSStatus? {
        final class Box: @unchecked Sendable { var st: OSStatus? }
        let box = Box(), sem = DispatchSemaphore(value: 0)
        DispatchQueue.global(qos: .utility).async {
            if let desc = NSAppleEventDescriptor(bundleIdentifier: id).aeDesc {
                box.st = AEDeterminePermissionToAutomateTarget(desc, typeWildCard, typeWildCard, ask)
            }
            sem.signal()
        }
        if sem.wait(timeout: .now() + wait) == .timedOut {
            if !ask { lock.lock(); unresponsive.insert(id); lock.unlock() }   // 詢問時逾時只是使用者還沒回答
            return nil
        }
        return box.st
    }

    static func openAppManagementSettings() { openLink("x-apple.systempreferences:com.apple.preference.security?Privacy_AppBundles") }
    static func openFullDiskAccessSettings() {
        // 試著讀一次受保護的檔案（會被拒絕），Stackvane 才會出現在系統設定的清單裡
        let f = open(Shell.home + "/Library/Application Support/com.apple.TCC/TCC.db", O_RDONLY)
        if f >= 0 { close(f) }
        openLink("x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") }
    static func openAutomationSettings() { openLink("x-apple.systempreferences:com.apple.preference.security?Privacy_Automation") }
    private static func openLink(_ link: String) { if let u = URL(string: link) { NSWorkspace.shared.open(u) } }
}

/// 權限精靈的狀態：視窗開著時每 2 秒重新檢查，你在系統設定打開後會自動變成「已允許」
@MainActor
final class PermissionsModel: ObservableObject {
    @Published var appManagement: Permissions.State = .checking
    @Published var automation = Permissions.AutomationReport()
    @Published var automationChecked = false
    @Published var requesting = false
    @Published var login: SMAppService.Status = SMAppService.mainApp.status
    @Published var notifications: UNAuthorizationStatus = .notDetermined
    @Published var fullDisk: Permissions.State = .checking
    private var timer: Timer?
    private var automationRunning = false

    // MARK: 一步一步引導

    /// 依序打開。前兩個要在系統設定裡打開，打開後自動跳到下一個；後兩個由 macOS 直接詢問
    enum Step: String, CaseIterable { case appManagement, fullDisk, automation, notifications }
    @Published private(set) var step: Step? { didSet { UserDefaults.standard.set(step?.rawValue, forKey: Self.stepKey) } }
    private static let stepKey = "permissionsStep"
    private var asked: Step?              // 這一步已經帶使用者去打開了
    private var notificationsKnown = false
    var savedStep: Step? { UserDefaults.standard.string(forKey: Self.stepKey).flatMap(Step.init) }

    func guide() {
        asked = nil
        step = savedStep ?? .appManagement
        advance()
    }
    func endGuide() { if step != nil { step = nil } }

    /// 這一步不用做了嗎；nil = 還在檢查
    private func settled(_ s: Step) -> Bool? {
        switch s {
        case .appManagement: appManagement == .checking ? nil : appManagement == .granted || appManagement == .notNeeded
        case .fullDisk: fullDisk == .checking ? nil : fullDisk == .granted
        // 以前拒絕過的是使用者的決定，不再問
        case .automation: automationChecked ? automation.notAsked.isEmpty : nil
        case .notifications: notificationsKnown ? notifications != .notDetermined : nil
        }
    }

    private func advance() {
        while let s = step {
            guard let ok = settled(s) else { return }      // 下次檢查再看
            if ok { move(past: s); continue }
            guard asked != s else { return }
            asked = s
            switch s {
            case .appManagement: Permissions.openAppManagementSettings()
            case .fullDisk: Permissions.openFullDiskAccessSettings()
            case .automation: requestAutomation()
            case .notifications: requestNotifications()
            }
            return
        }
    }

    private func move(past s: Step) {
        let all = Step.allCases
        step = all.firstIndex(of: s).flatMap { $0 + 1 < all.count ? all[$0 + 1] : nil }
        if step == nil { AppDelegate.shared.openPermissions() }      // 做完了，回到精靈
    }

    func skip() { if let s = step { move(past: s); advance() } }

    /// 在這裡按「允許」就是要收到通知：同時打開設定裡的開關（預設關閉）
    func requestNotifications() {
        Task { @MainActor in
            if await Notifier.request() { UserDefaults.standard.set(true, forKey: "notifyNewUpdates") }
            notifications = await Notifier.status()
            if step == .notifications { skip() }
        }
    }

    func start() {
        if !automationRunning { Permissions.forgetQuitTargets() }
        refresh()
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { _ in
            Task { @MainActor in AppDelegate.shared.permissionsModel.refresh() }
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    func refresh() {
        // 每 2 秒跑一次：沒變就不要重設，免得整個視窗一直重畫
        let l = SMAppService.mainApp.status
        if l != login { login = l }
        Task { @MainActor in
            let s = await Notifier.status()
            if s != self.notifications { self.notifications = s }
            self.notificationsKnown = true
        }
        let fd: Permissions.State = Uninstaller.canReadPrivateData ? .granted : .denied
        if fd != fullDisk { fullDisk = fd }
        PasswordVault.shared.refresh()
        defer { advance() }
        let store = Store.shared
        if store.items.isEmpty && store.loading { appManagement = .checking; return }
        let items = store.items
        // App 管理：依最近的更新結果（見 Permissions.appManagement）
        let am = Permissions.appManagement(items: items)
        if am != appManagement { appManagement = am }
        // 自動化：可能要等，上一次還沒做完就不重複
        guard !automationRunning else { return }
        automationRunning = true
        Task.detached(priority: .utility) {
            let rep = Permissions.automationReport()
            await MainActor.run {
                let m = AppDelegate.shared.permissionsModel
                if m.automation != rep { m.automation = rep }
                if !m.automationChecked { m.automationChecked = true }
                m.automationRunning = false
            }
        }
    }

    /// 「允許…」按鈕：讓 macOS 為還沒問過的 App 跳出詢問
    func requestAutomation() {
        guard !requesting else { return }
        requesting = true
        let ids = automation.notAskedIDs
        Task.detached(priority: .userInitiated) {
            Permissions.requestAutomation(ids)
            await MainActor.run {
                let m = AppDelegate.shared.permissionsModel
                m.requesting = false
                if m.step == .automation { m.skip() }      // 沒回答的不要一直問
                m.refresh()
            }
        }
    }

    /// 自動化真的打開了：有已允許的 App，而且沒有被拒絕或還沒問過的
    var automationOK: Bool { !automation.granted.isEmpty && automation.denied.isEmpty && automation.notAsked.isEmpty }

    var allGood: Bool { appManagement != .denied && fullDisk == .granted && automation.denied.isEmpty && automation.notAsked.isEmpty }
}

struct PermissionsView: View {
    @ObservedObject var model: PermissionsModel
    @ObservedObject var setup = HomebrewSetup.shared
    @ObservedObject var vault = PasswordVault.shared
    var done: () -> Void
    var hadHomebrew = Shell.which("brew") != nil      // 打開精靈時就有的話，不用列出來

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 46, height: 46)
                VStack(alignment: .leading, spacing: 3) {
                    Text(L("Set up permissions")).font(.system(size: 19, weight: .bold))
                    Text(L("Listed from most to least important. Each button takes you to the right page in System Settings."))
                        .font(.system(size: 12)).foregroundStyle(Theme.dim).fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.bottom, 2)

            // 卡片比螢幕高時可以捲動，引導時捲到目前這一步
            ScrollViewReader { scroll in
                ScrollView { VStack(alignment: .leading, spacing: 14) { cards }.padding(.horizontal, 8).padding(.vertical, 7) }
                    .frame(height: min(700, (NSScreen.main?.visibleFrame.height ?? 800) - 220))
                    .padding(.horizontal, -8)
                    .onChange(of: model.step) { _, s in if let s { withAnimation { scroll.scrollTo(AnyHashable(s), anchor: .center) } } }
            }

            HStack {
                Text(L("You can open this again from Settings or the menu bar panel."))
                    .font(.system(size: 11)).foregroundStyle(Theme.dim)
                Spacer()
                if model.step == nil, !model.allGood {
                    Button(L("Set Up Everything")) { model.guide() }.buttonStyle(NeonButtonStyle(color: Theme.cyan, filled: true))
                }
                Button { model.refresh() } label: { Label(L("Check Again"), systemImage: "arrow.clockwise") }
                    .buttonStyle(NeonButtonStyle(color: Theme.dim))
                Button(L("Done")) { done() }
                    .buttonStyle(NeonButtonStyle(color: Theme.green, filled: model.allGood))
                    .keyboardShortcut(.defaultAction)
            }
            .padding(.top, 2)
        }
        .padding(.horizontal, 22).padding(.bottom, 20).padding(.top, 34)
        .frame(width: 600)
        .background(TechBackground())
        .foregroundStyle(Theme.text)
        .themed()
    }

    @ViewBuilder private var cards: some View {
            if !hadHomebrew {
                card(n: 0, title: "Homebrew", tag: L("Recommended"), tagColor: Theme.cyan, symbol: "mug",
                     detail: L("Homebrew installs and updates most apps and tools. Stackvane can download its official installer for you."), steps: nil) { EmptyView() } action: {
                    if setup.installed { Label(L("Installed"), systemImage: "checkmark.circle.fill").font(.system(size: 13, weight: .bold)).foregroundStyle(Theme.green) }
                    else { HomebrewSetupButton() }
                }
            }

            // 1. App 管理
            card(n: 1, step: .appManagement, title: L("App Management"), tag: L("Required"), tagColor: Theme.orange, symbol: "app.badge.checkmark",
                 detail: L("Required to update Homebrew apps: macOS only lets apps with this permission replace other apps in the Applications folder."),
                 steps: appOK ? nil : L("In the page that opens, turn on Stackvane. If it isn't listed, click + and choose Stackvane.app.")) {
                if !appOK { appStatus }
            } action: {
                if appOK { enabledBadge { Permissions.openAppManagementSettings() } } else {
                    Button(L("Open System Settings…")) { Permissions.openAppManagementSettings() }
                        .buttonStyle(NeonButtonStyle(color: Theme.cyan, filled: true))
                }
            }

            // 2. 完全取用磁碟
            card(n: 2, step: .fullDisk, title: L("Full Disk Access"), tag: L("Recommended"), tagColor: Theme.cyan, symbol: "internaldrive",
                 detail: L("Needed to remove everything an app leaves behind. Without it, macOS keeps other apps' data out of reach."),
                 steps: model.fullDisk == .granted ? nil : L("In the page that opens, turn on Stackvane. If macOS asks to quit Stackvane, choose Quit & Reopen: it continues where it left off.")) {
                if model.fullDisk == .denied { status(L("Not enabled yet"), Theme.orange, "exclamationmark.triangle.fill") }
            } action: {
                if model.fullDisk == .granted { enabledBadge { Permissions.openFullDiskAccessSettings() } } else {
                    Button(L("Open System Settings…")) { Permissions.openFullDiskAccessSettings() }
                        .buttonStyle(NeonButtonStyle(color: Theme.cyan, filled: true))
                }
            }

            // 3. 自動化
            card(n: 3, step: .automation, title: L("Automation"), tag: L("Recommended"), tagColor: Theme.cyan, symbol: "gearshape.2",
                 detail: L("Some apps must be quit before they can be updated, and Homebrew does this through Stackvane. When it's needed, macOS asks you once for each app to allow it."),
                 steps: automationSteps) {
                automationStatus
            } action: {
                let a = model.automation
                if !a.denied.isEmpty {
                    Button(L("Open System Settings…")) { Permissions.openAutomationSettings() }
                        .buttonStyle(NeonButtonStyle(color: Theme.cyan, filled: true))
                } else if !a.notAsked.isEmpty {
                    Button(model.requesting ? L("Waiting for your answer…") : L("Allow…")) { model.requestAutomation() }
                        .buttonStyle(NeonButtonStyle(color: Theme.cyan, filled: true))
                        .disabled(model.requesting)
                } else if model.automationOK {
                    enabledBadge { Permissions.openAutomationSettings() }
                } else {
                    Button(L("Open System Settings…")) { Permissions.openAutomationSettings() }
                        .buttonStyle(NeonButtonStyle(color: Theme.cyan))
                }
            }

            // 4. 通知
            card(n: 4, step: .notifications, title: L("Notifications"), tag: L("Optional"), tagColor: Theme.dim, symbol: "bell.badge",
                 detail: L("Optional: get a macOS notification when new updates are found, even when the panel is closed."),
                 steps: model.notifications == .denied ? L("In the page that opens, turn on Allow Notifications.") : nil) {
                if model.notifications == .denied { notificationStatus }
            } action: {
                switch model.notifications {
                case .authorized where Notifier.enabled, .provisional where Notifier.enabled:
                    enabledBadge { Notifier.openSettings() }
                case .notDetermined, .authorized, .provisional:
                    Button(L("Allow…")) { model.requestNotifications() }
                    .buttonStyle(NeonButtonStyle(color: Theme.cyan, filled: true))
                default:
                    Button(L("Open System Settings…")) { Notifier.openSettings() }
                        .buttonStyle(NeonButtonStyle(color: Theme.cyan, filled: true))
                }
            }

            // 5. 開機時自動啟動
            card(n: 5, title: L("Launch at login"), tag: L("Optional"), tagColor: Theme.dim, symbol: "power",
                 detail: L("Optional: keeps the menu bar icon and automatic update checks running after you restart."),
                 steps: model.login == .requiresApproval ? L("In the page that opens, turn on Stackvane.") : nil) {
                if model.login != .enabled { loginStatus }
            } action: {
                if model.login == .enabled { enabledBadge { SMAppService.openSystemSettingsLoginItems() } } else {
                    Button(L("Open System Settings…")) {
                        // 還沒開就先登記，這樣 Stackvane 才會出現在系統設定的清單裡
                        LoginItem.set(true)
                        SMAppService.openSystemSettingsLoginItems()
                        model.refresh()
                    }
                    .buttonStyle(NeonButtonStyle(color: Theme.cyan, filled: true))
                }
            }

            // 6. 管理員密碼：不是系統權限，選擇要不要記住
            card(n: 6, title: L("Administrator password"), tag: L("Optional"), tagColor: Theme.dim, symbol: "key",
                 detail: L("Used only when an update or uninstall needs it, and passed only to macOS (sudo). If you save it, updates and uninstalls you start can use it without asking."),
                 steps: nil) { EmptyView() } action: { PasswordPicker(vault: vault).labelsHidden().fixedSize() }
    }

    @ViewBuilder private var automationStatus: some View {
        let a = model.automation
        if !model.automationChecked {
            status(L("Checking…"), Theme.cyan, "hourglass")
        } else if !a.denied.isEmpty {
            status(L("Turned off for: %@", a.denied.joined(separator: ", ")), Theme.orange, "exclamationmark.triangle.fill")
        } else if !a.notAsked.isEmpty {
            status(L("Not allowed yet: %@", a.notAsked.joined(separator: ", ")), Theme.orange, "exclamationmark.triangle.fill")
        } else if !a.granted.isEmpty {
            status(L("Allowed: %@", a.granted.joined(separator: ", ")), Theme.dim, "checkmark.circle")
        } else {
            status(L("None of these apps are running right now. macOS asks the first time one needs to be quit."), Theme.dim, "info.circle")
        }
    }

    private var automationSteps: String? {
        let a = model.automation
        if !a.denied.isEmpty { return L("In the page that opens, expand Stackvane and turn on the apps listed above.") }
        if !a.notAsked.isEmpty { return L("After you click Allow…, macOS asks once for each app. Click OK in each dialog.") }
        return nil
    }

    private var appOK: Bool { model.appManagement == .granted || model.appManagement == .notNeeded }

    /// 權限已經打開時，取代「打開系統設定…」按鈕的綠色標示；按下去一樣會跳到系統設定的那一頁
    private func enabledBadge(_ open: @escaping () -> Void) -> some View {
        Button(action: open) {
            Label(L("Enabled"), systemImage: "checkmark.circle.fill")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Theme.green)
                .padding(.horizontal, 14).padding(.vertical, 8)
                .background(Capsule().fill(Theme.green.opacity(0.14)))
                .overlay(Capsule().stroke(Theme.green.opacity(0.55), lineWidth: 1))
                .shadow(color: Theme.green.opacity(0.35), radius: 6)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help(L("Open System Settings…"))
        .onHover { inside in if inside { NSCursor.pointingHand.push() } else { NSCursor.pop() } }
    }

    @ViewBuilder private var appStatus: some View {
        switch model.appManagement {
        case .checking: status(L("Checking…"), Theme.cyan, "hourglass")
        case .granted: status(L("Allowed"), Theme.green, "checkmark.circle.fill")
        case .denied: status(L("Not enabled yet"), Theme.orange, "exclamationmark.triangle.fill")
        case .notNeeded: status(L("Not needed: no Homebrew apps installed"), Theme.dim, "minus.circle")
        case .unknown: status(L("macOS doesn't let apps check this. Make sure Stackvane is turned on in System Settings."), Theme.cyan, "info.circle")
        }
    }

    @ViewBuilder private var loginStatus: some View {
        switch model.login {
        case .enabled: status(L("On"), Theme.green, "checkmark.circle.fill")
        case .requiresApproval: status(L("Waiting for approval in System Settings"), Theme.orange, "clock")
        default: status(L("Off"), Theme.dim, "circle")
        }
    }

    @ViewBuilder private var notificationStatus: some View {
        status(L("Turned off in System Settings"), Theme.orange, "exclamationmark.triangle.fill")
    }

    private func status(_ text: String, _ color: Color, _ symbol: String) -> some View {
        Label(text, systemImage: symbol).font(.system(size: 12, weight: .semibold)).foregroundStyle(color)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func card<S: View, A: View>(n: Int, step: PermissionsModel.Step? = nil, title: String, tag: String?, tagColor: Color, symbol: String, detail: String,
                                        steps: String?, @ViewBuilder status: () -> S, @ViewBuilder action: () -> A) -> some View {
        HStack(alignment: .center, spacing: 14) {
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 9).fill(Theme.cyan.opacity(0.12)).frame(width: 40, height: 40)
                Image(systemName: symbol).font(.system(size: 17, weight: .semibold)).foregroundStyle(Theme.cyan)
                    .frame(width: 40, height: 40).accessibilityHidden(true)
                // 排序編號
                if n > 0 {
                    Text("\(n)").font(.system(size: 10, weight: .heavy, design: .rounded)).foregroundStyle(Theme.onAccent)
                        .frame(width: 16, height: 16).background(Circle().fill(Theme.cyan)).offset(x: -6, y: -6)
                }
            }
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text(title).font(.system(size: 14, weight: .bold)).fixedSize(horizontal: false, vertical: true)
                    if let tag { Chip(text: tag, color: tagColor) }
                }
                Text(detail).font(.system(size: 12)).foregroundStyle(Theme.dim).fixedSize(horizontal: false, vertical: true)
                status()
                if let steps {
                    Label(steps, systemImage: "hand.point.right.fill")
                        .font(.system(size: 11, weight: .medium)).foregroundStyle(Theme.orange)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 8) {
                action().named(for: title)
                if let step, step == model.step {
                    Button(L("Skip This Step")) { model.skip() }.buttonStyle(.plain).font(.system(size: 11)).foregroundStyle(Theme.dim).named(for: title)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel()
        .overlay { if let step, step == model.step { RoundedRectangle(cornerRadius: 12).stroke(Theme.cyan, lineWidth: 2) } }
        .id(step.map(AnyHashable.init) ?? AnyHashable(title))
    }
}

/// 管理員密碼：每次詢問，或存在鑰匙圈
struct PasswordPicker: View {
    @ObservedObject var vault: PasswordVault
    var body: some View {
        Picker(L("Administrator password"), selection: Binding(get: { vault.saved }, set: { on in
            // 等選單收起來再跳出視窗
            DispatchQueue.main.async { if on { if !vault.saved { vault.askAndSave() } } else { vault.forget() } }
        })) {
            Text(L("Ask every time")).tag(false)
            Text(L("Save in Keychain")).tag(true)
        }
    }
}
