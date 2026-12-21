import AppKit
import ServiceManagement
import SwiftUI

/// Stackvane 需要的權限，以及怎麼檢查。（做法參考 Hopsheet 的權限精靈）
/// 依照「Stackvane 有多依賴它」由上到下排列：
/// 1. App 管理（必要）：沒有它就不能替換 App
/// 2. 自動化（需要時）：有些 App 要先結束才能替換，brew 用 AppleScript 叫它結束
/// 3. 開機時自動啟動（選用）
/// 4. 管理員密碼：不是系統權限，只是說明
enum Permissions {
    enum State: Equatable { case checking, granted, denied, notNeeded, unknown }

    /// 「App 管理」：brew 更新 Homebrew App 時要換掉「應用程式」資料夾裡的 App，
    /// macOS 只允許有這個權限的 App 這麼做（否則會出現 Operation not permitted）。
    /// 系統沒有可以直接查詢的 API，所以實際試一次：在一個 Homebrew App 裡建立一個空檔案再立刻刪掉，
    /// 跟 brew 更新時做的事相同。被擋下時，macOS 也會把 Stackvane 加進設定裡的清單。
    static func appManagement(items: [Item]) -> State {
        let fm = FileManager.default
        let apps = items.filter { $0.source == .brewCask }.compactMap(\.path).filter { $0.hasSuffix(".app") }
        guard !apps.isEmpty else { return .notNeeded }
        for app in apps where fm.isWritableFile(atPath: app + "/Contents") {
            let probe = app + "/Contents/.stackvane-permission-check"
            unlink(probe)
            let fd = open(probe, O_CREAT | O_WRONLY | O_EXCL, 0o600)
            if fd >= 0 {
                close(fd)
                unlink(probe)
                return .granted
            }
            if errno == EPERM { return .denied }   // 被 App 管理擋下
            // 其他錯誤（例如這個 App 的檔案權限不同）就換下一個 App 試
        }
        return .unknown
    }

    /// 「自動化」：檢查正在執行的 Homebrew App 裡，有哪些已經被拒絕讓 Stackvane 控制。
    /// 不會跳出詢問視窗；沒被問過的 App，等 brew 第一次要結束它時 macOS 才會問。
    /// 有些 App（例如 Thunderbird）不回應這個查詢，會一直卡住，所以每個 App 最多等 1.5 秒；
    /// 沒回應的 App 記下來，這次執行期間不再問它。
    static func automationDenied(items: [Item]) -> [String] {
        let running = Set(NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier))
        var denied: [String] = []
        for it in items where it.source == .brewCask {
            guard let p = it.path, let id = Bundle(path: p)?.bundleIdentifier, running.contains(id),
                  !unresponsive.contains(id) else { continue }
            if query(id) == OSStatus(errAEEventNotPermitted) { denied.append(it.name) }
        }
        return denied.sorted()
    }

    nonisolated(unsafe) private static var unresponsive = Set<String>()

    private static func query(_ id: String) -> OSStatus? {
        final class Box: @unchecked Sendable { var st: OSStatus? }
        let box = Box(), sem = DispatchSemaphore(value: 0)
        DispatchQueue.global(qos: .utility).async {
            if let desc = NSAppleEventDescriptor(bundleIdentifier: id).aeDesc {
                box.st = AEDeterminePermissionToAutomateTarget(desc, typeWildCard, typeWildCard, false)
            }
            sem.signal()
        }
        if sem.wait(timeout: .now() + 1.5) == .timedOut {
            unresponsive.insert(id)
            return nil
        }
        return box.st
    }

    static func openAppManagementSettings() { openLink("x-apple.systempreferences:com.apple.preference.security?Privacy_AppBundles") }
    static func openAutomationSettings() { openLink("x-apple.systempreferences:com.apple.preference.security?Privacy_Automation") }
    private static func openLink(_ link: String) { if let u = URL(string: link) { NSWorkspace.shared.open(u) } }
}

/// 權限精靈的狀態：視窗開著時每 2 秒重新檢查，你在系統設定打開後會自動變成「已允許」
@MainActor
final class PermissionsModel: ObservableObject {
    @Published var appManagement: Permissions.State = .checking
    @Published var automationDenied: [String] = []
    @Published var login: SMAppService.Status = SMAppService.mainApp.status
    private var timer: Timer?
    private var automationRunning = false

    func start() {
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
        login = SMAppService.mainApp.status
        let store = Store.shared
        if store.items.isEmpty && store.loading { appManagement = .checking; return }
        let items = store.items
        // App 管理：很快，已經允許就不用一直試
        if appManagement != .granted {
            Task.detached(priority: .utility) {
                let st = Permissions.appManagement(items: items)
                await MainActor.run { AppDelegate.shared.permissionsModel.appManagement = st }
            }
        }
        // 自動化：可能要等，上一次還沒做完就不重複
        guard !automationRunning else { return }
        automationRunning = true
        Task.detached(priority: .utility) {
            let denied = Permissions.automationDenied(items: items)
            await MainActor.run {
                let m = AppDelegate.shared.permissionsModel
                m.automationDenied = denied
                m.automationRunning = false
            }
        }
    }

    var allGood: Bool { (appManagement == .granted || appManagement == .notNeeded) && automationDenied.isEmpty }
}

struct PermissionsView: View {
    @ObservedObject var model: PermissionsModel
    var done: () -> Void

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

            // 1. App 管理
            card(n: 1, title: L("App Management"), tag: L("Required"), tagColor: Theme.orange, symbol: "app.badge.checkmark",
                 detail: L("Required to update Homebrew apps: macOS only lets apps with this permission replace other apps in the Applications folder."),
                 steps: !(model.appManagement == .denied || model.appManagement == .unknown) ? nil : L("In the page that opens, turn on Stackvane. If it isn't listed, click + and choose Stackvane.app.")) {
                appStatus
            } action: {
                Button(L("Open System Settings…")) { Permissions.openAppManagementSettings() }
                    .buttonStyle(NeonButtonStyle(color: Theme.cyan, filled: !appOK))
            }

            // 2. 自動化
            card(n: 2, title: L("Automation"), tag: L("As needed"), tagColor: Theme.cyan, symbol: "gearshape.2",
                 detail: L("Some apps must be quit before they can be updated, and Homebrew does this through Stackvane. macOS asks once for each app."),
                 steps: model.automationDenied.isEmpty ? nil : L("In the page that opens, expand Stackvane and turn on the apps listed above.")) {
                if model.automationDenied.isEmpty {
                    status(L("macOS asks when needed"), Theme.green, "checkmark.circle.fill")
                } else {
                    status(L("Turned off for: %@", model.automationDenied.joined(separator: ", ")), Theme.orange, "exclamationmark.triangle.fill")
                }
            } action: {
                Button(L("Open System Settings…")) { Permissions.openAutomationSettings() }
                    .buttonStyle(NeonButtonStyle(color: Theme.cyan, filled: !model.automationDenied.isEmpty))
            }

            // 3. 開機時自動啟動
            card(n: 3, title: L("Launch at login"), tag: L("Optional"), tagColor: Theme.dim, symbol: "power",
                 detail: L("Optional: keeps the menu bar icon and automatic update checks running after you restart."),
                 steps: model.login == .requiresApproval ? L("In the page that opens, turn on Stackvane.") : nil) {
                loginStatus
            } action: {
                Button(L("Open System Settings…")) {
                    // 還沒開就先登記，這樣 Stackvane 才會出現在系統設定的清單裡
                    if model.login != .enabled { LoginItem.set(true) }
                    SMAppService.openSystemSettingsLoginItems()
                    model.refresh()
                }
                .buttonStyle(NeonButtonStyle(color: Theme.cyan, filled: model.login == .requiresApproval))
            }

            // 管理員密碼：不是系統權限，不用設定
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "key").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.dim)
                VStack(alignment: .leading, spacing: 2) {
                    Text(L("Administrator password")).font(.system(size: 12, weight: .bold))
                    Text(L("Not a permission: Stackvane asks only when an update needs it (such as App Store updates). It goes straight to macOS and is never saved."))
                        .font(.system(size: 11)).foregroundStyle(Theme.dim).fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, 14)

            HStack {
                Text(L("You can open this again from Settings or the menu bar panel."))
                    .font(.system(size: 11)).foregroundStyle(Theme.dim)
                Spacer()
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
        .preferredColorScheme(.dark)
    }

    private var appOK: Bool { model.appManagement == .granted || model.appManagement == .notNeeded }

    @ViewBuilder private var appStatus: some View {
        switch model.appManagement {
        case .checking: status(L("Checking…"), Theme.cyan, "hourglass")
        case .granted: status(L("Allowed"), Theme.green, "checkmark.circle.fill")
        case .denied: status(L("Not allowed yet"), Theme.orange, "exclamationmark.triangle.fill")
        case .notNeeded: status(L("Not needed: no Homebrew apps installed"), Theme.dim, "minus.circle")
        case .unknown: status(L("Can't check right now"), Theme.dim, "questionmark.circle")
        }
    }

    @ViewBuilder private var loginStatus: some View {
        switch model.login {
        case .enabled: status(L("On"), Theme.green, "checkmark.circle.fill")
        case .requiresApproval: status(L("Waiting for approval in System Settings"), Theme.orange, "clock")
        default: status(L("Off"), Theme.dim, "circle")
        }
    }

    private func status(_ text: String, _ color: Color, _ symbol: String) -> some View {
        Label(text, systemImage: symbol).font(.system(size: 12, weight: .semibold)).foregroundStyle(color)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func card<S: View, A: View>(n: Int, title: String, tag: String?, tagColor: Color, symbol: String, detail: String,
                                        steps: String?, @ViewBuilder status: () -> S, @ViewBuilder action: () -> A) -> some View {
        HStack(alignment: .center, spacing: 14) {
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 9).fill(Theme.cyan.opacity(0.12)).frame(width: 40, height: 40)
                Image(systemName: symbol).font(.system(size: 17, weight: .semibold)).foregroundStyle(Theme.cyan)
                    .frame(width: 40, height: 40)
                // 排序編號
                Text("\(n)").font(.system(size: 10, weight: .heavy, design: .rounded)).foregroundStyle(.black)
                    .frame(width: 16, height: 16).background(Circle().fill(Theme.cyan)).offset(x: -6, y: -6)
            }
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text(title).font(.system(size: 14, weight: .bold))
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
            action()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel()
    }
}
