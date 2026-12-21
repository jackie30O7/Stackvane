import AppKit
import ServiceManagement
import SwiftUI

/// Stackvane 需要的權限，以及怎麼檢查。（做法參考 Hopsheet 的權限精靈）
enum Permissions {
    enum State: Equatable { case checking, granted, denied, notNeeded, unknown }

    /// 「App 管理」：brew 更新 Homebrew App 時要換掉「應用程式」資料夾裡的 App，
    /// macOS 只允許有這個權限的 App 這麼做（否則會出現 Operation not permitted）。
    /// 系統沒有可以直接查詢的 API，所以實際試一次：在一個 Homebrew App 裡建立一個空檔案再立刻刪掉，
    /// 跟 brew 更新時做的事相同。第一次被擋時，macOS 也會把 Stackvane 加進設定裡的清單。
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

    static func openAppManagementSettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AppBundles")!)
    }
}

/// 權限精靈的狀態：視窗開著時每 2 秒重新檢查，你在系統設定打開後會自動變成「已允許」
@MainActor
final class PermissionsModel: ObservableObject {
    @Published var appManagement: Permissions.State = .checking
    @Published var login: SMAppService.Status = SMAppService.mainApp.status
    private var timer: Timer?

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
        // 已經允許就不用一直試
        if appManagement == .granted { return }
        let items = store.items
        Task.detached(priority: .utility) {
            let st = Permissions.appManagement(items: items)
            await MainActor.run { AppDelegate.shared.permissionsModel.appManagement = st }
        }
    }

    var allGood: Bool { appManagement == .granted || appManagement == .notNeeded }
}

struct PermissionsView: View {
    @ObservedObject var model: PermissionsModel
    var done: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 44, height: 44)
                VStack(alignment: .leading, spacing: 3) {
                    Text(L("Set up permissions")).font(.system(size: 19, weight: .bold))
                    Text(L("Stackvane only asks for what it needs to update your apps."))
                        .font(.system(size: 12)).foregroundStyle(Theme.dim)
                }
            }

            card(title: L("App Management"), tag: L("Required"), tagColor: Theme.orange, symbol: "app.badge.checkmark",
                 detail: L("Required to update Homebrew apps: macOS only lets apps with this permission replace other apps in the Applications folder."),
                 hint: model.appManagement == .denied ? L("Turn on Stackvane in System Settings › Privacy & Security › App Management.") : nil) {
                appStatus
            } action: {
                if model.appManagement == .denied || model.appManagement == .unknown {
                    Button(L("Open System Settings…")) { Permissions.openAppManagementSettings() }
                        .buttonStyle(NeonButtonStyle(color: Theme.cyan, filled: true))
                }
            }

            card(title: L("Launch at login"), tag: L("Optional"), tagColor: Theme.dim, symbol: "power",
                 detail: L("Optional: keeps the menu bar icon and automatic update checks running after you restart."), hint: nil) {
                loginStatus
            } action: {
                switch model.login {
                case .enabled: EmptyView()
                case .requiresApproval:
                    Button(L("Open System Settings…")) { SMAppService.openSystemSettingsLoginItems() }
                        .buttonStyle(NeonButtonStyle(color: Theme.cyan))
                default:
                    Button(L("Turn On")) { LoginItem.set(true); model.refresh() }
                        .buttonStyle(NeonButtonStyle(color: Theme.cyan))
                }
            }

            card(title: L("Administrator password"), tag: nil, tagColor: Theme.dim, symbol: "key",
                 detail: L("Not a permission: Stackvane asks only when an update needs it (such as App Store updates). It goes straight to macOS and is never saved."),
                 hint: nil) {
                status(L("Asked when needed"), Theme.dim, "info.circle")
            } action: { EmptyView() }

            HStack {
                Text(L("You can open this again from Settings or the menu bar panel."))
                    .font(.system(size: 11)).foregroundStyle(Theme.dim)
                Spacer()
                Button { model.appManagement = model.appManagement == .granted ? .granted : .checking; model.refresh() } label: {
                    Label(L("Check Again"), systemImage: "arrow.clockwise")
                }
                .buttonStyle(NeonButtonStyle(color: Theme.dim))
                Button(L("Done")) { done() }
                    .buttonStyle(NeonButtonStyle(color: Theme.green, filled: model.allGood))
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(22)
        .frame(width: 560)
        .background(TechBackground())
        .foregroundStyle(Theme.text)
        .preferredColorScheme(.dark)
    }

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
    }

    private func card<S: View, A: View>(title: String, tag: String?, tagColor: Color, symbol: String, detail: String, hint: String?,
                                        @ViewBuilder status: () -> S, @ViewBuilder action: () -> A) -> some View {
        HStack(alignment: .top, spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 9).fill(Theme.cyan.opacity(0.12))
                Image(systemName: symbol).font(.system(size: 17, weight: .semibold)).foregroundStyle(Theme.cyan)
            }
            .frame(width: 40, height: 40)
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text(title).font(.system(size: 14, weight: .bold))
                    if let tag { Chip(text: tag, color: tagColor) }
                }
                Text(detail).font(.system(size: 12)).foregroundStyle(Theme.dim).fixedSize(horizontal: false, vertical: true)
                if let hint {
                    Text(hint).font(.system(size: 11, weight: .medium)).foregroundStyle(Theme.orange)
                        .fixedSize(horizontal: false, vertical: true)
                }
                status()
            }
            Spacer(minLength: 8)
            action()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel()
    }
}
