import SwiftUI

/// 設定視窗的資料。命令列工具附的 Swift 沒有 @State 巨集，所以用 ObservableObject。
@MainActor
final class SettingsModel: ObservableObject {
    private let d = UserDefaults.standard

    @Published var language = Prefs.language {
        didSet { d.set(language, forKey: "language") }
    }
    @Published var launchAtLogin = LoginItem.isEnabled {
        didSet { if launchAtLogin != LoginItem.isEnabled { LoginItem.set(launchAtLogin); launchAtLogin = LoginItem.isEnabled } }
    }
    @Published var interval = Prefs.checkIntervalHours {
        didSet { d.set(interval, forKey: "checkIntervalHours") }
    }
    @Published var checkAtLaunch = Prefs.checkAtLaunch {
        didSet { d.set(checkAtLaunch, forKey: "checkAtLaunch") }
    }
    @Published var showDependencies = UserDefaults.standard.bool(forKey: "showDependencies") {
        didSet { d.set(showDependencies, forKey: "showDependencies") }
    }
    @Published var hidden = Prefs.hiddenSources {
        didSet { d.set(hidden.map(\.rawValue).sorted().joined(separator: ","), forKey: "hiddenSources") }
    }

    func binding(for s: Source) -> Binding<Bool> {
        Binding(get: { !self.hidden.contains(s) },
                set: { on in if on { self.hidden.remove(s) } else { self.hidden.insert(s) } })
    }
}

struct SettingsView: View {
    @ObservedObject var model: SettingsModel
    @ObservedObject var store = Store.shared

    private let intervals = [0, 1, 3, 6, 12, 24]

    var body: some View {
        Form {
            Section(L("General")) {
                Picker(L("Language"), selection: $model.language) {
                    Text(L("System Default")).tag("")
                    ForEach(Localization.languages, id: \.code) { Text($0.name).tag($0.code) }
                }
                HStack {
                    Text(L("Some changes, such as right-to-left layout, apply after relaunching."))
                        .font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Button(L("Relaunch Now")) { Relauncher.relaunch() }
                }
                Toggle(L("Launch at login"), isOn: $model.launchAtLogin)
                Button(L("Permissions…")) { AppDelegate.shared.openPermissions() }
            }

            Section(L("Update Checks")) {
                Picker(L("Check automatically"), selection: $model.interval) {
                    ForEach(intervals, id: \.self) { h in
                        Text(h == 0 ? L("Off") : h == 1 ? L("Every hour") : L("Every %@ hours", h)).tag(h)
                    }
                }
                Toggle(L("Check when Stackvane starts"), isOn: $model.checkAtLaunch)
                Toggle(L("Show Homebrew dependencies in the list"), isOn: $model.showDependencies)
            }

            Section {
                ForEach(store.availableSources) { s in
                    Toggle(isOn: model.binding(for: s)) { Label(s.title, systemImage: s.symbol) }
                }
            } header: {
                Text(L("Sources"))
            } footer: {
                Text(L("Hidden sources are left out of the list, the update count and the menu bar light."))
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section(L("Menu Bar Icon")) {
                legend(.upToDate, L("Green: everything is up to date"))
                legend(.updates, L("Red: updates are available"))
                legend(.updating, L("Cyan: updating"))
                legend(.unknown, L("Hollow: checking, or not checked yet"))
            }

            Section {
                HStack {
                    Text(L("Version"))
                    Spacer()
                    Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—").foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 520, height: 600)
    }

    private func legend(_ s: StatusIcon.State, _ text: String) -> some View {
        HStack(spacing: 10) {
            Image(nsImage: StatusIcon.image(s))
            Text(text)
        }
    }
}
