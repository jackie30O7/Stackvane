import SwiftUI

/// 設定視窗的資料。命令列工具附的 Swift 沒有 @State 巨集，所以用 ObservableObject。
@MainActor
final class SettingsModel: ObservableObject {
    private let d = UserDefaults.standard

    @Published var selfMadeFolder = UserDefaults.standard.string(forKey: "selfMadeFolder") ?? "" {
        didSet { d.set(selfMadeFolder, forKey: "selfMadeFolder"); Store.shared.refresh(checkUpdates: true) }
    }

    func chooseSelfMadeFolder() {
        let p = NSOpenPanel()
        p.canChooseFiles = false
        p.canChooseDirectories = true
        p.allowsMultipleSelection = false
        p.prompt = L("Choose")
        p.message = L("Pick the folder that holds your own apps and their source folders.")
        if p.runModal() == .OK, let u = p.url { selfMadeFolder = u.path }
    }

    @Published var language = Prefs.language {
        didSet { d.set(language, forKey: "language") }
    }
    @Published var launchAtLogin = LoginItem.isEnabled {
        didSet { if launchAtLogin != LoginItem.isEnabled { LoginItem.set(launchAtLogin); launchAtLogin = LoginItem.isEnabled } }
    }
    @Published var terminalCommand = CLI.isLinked {
        didSet { if terminalCommand != CLI.isLinked { _ = CLI.link(terminalCommand); terminalCommand = CLI.isLinked } }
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
    @Published var notify = Notifier.enabled {
        didSet {
            guard notify != Notifier.enabled else { return }   // 只是跟著別處的改變更新顯示
            d.set(notify, forKey: "notifyNewUpdates")
            if notify { Task { await Notifier.request() } }   // 還沒問過時讓 macOS 詢問；已允許或已拒絕時不會再跳
        }
    }
    @Published var autoUpdate = AutoUpdate.enabled {
        didSet { d.set(autoUpdate, forKey: "autoUpdateDevTools") }
    }
    @Published var recipeState = RecipeSync.state

    /// 每次打開設定時重讀：開機啟動可能在系統設定或權限精靈改過，食譜可能在背景同步過
    func reload() {
        if launchAtLogin != LoginItem.isEnabled { launchAtLogin = LoginItem.isEnabled }
        if terminalCommand != CLI.isLinked { terminalCommand = CLI.isLinked }
        syncNotify()
        recipeState = RecipeSync.state
        if selfCheck != .checking { selfCheck = .idle }
    }

    /// 通知可能在權限精靈打開過：開關跟著變
    func syncNotify() { if notify != Notifier.enabled { notify = Notifier.enabled } }

    // MARK: 檢查 Stackvane 自己的更新
    enum SelfCheck: Equatable { case idle, checking, upToDate, available(String), failed }
    @Published var selfCheck: SelfCheck = .idle

    /// 清單裡代表 Stackvane 自己的那一項
    /// （不在「應用程式」資料夾時清單裡沒有它，直接讀自己）
    var selfItem: Item? {
        let path = Bundle.main.bundlePath
        return Store.shared.items.first { $0.path == path } ?? (InstallPlace.isTemporary(path) ? nil : Inventory.appItem(path, brew: nil))
    }

    func checkSelf() {
        if InstallPlace.isTemporary(Bundle.main.bundlePath) { InstallPlace.explain(); return }
        guard selfCheck != .checking, let it = selfItem else { selfCheck = .failed; return }
        selfCheck = .checking
        DispatchQueue.global(qos: .userInitiated).async {
            let (found, note) = UpdateCheck.codeHosts([it], evenIfOff: true)
            DispatchQueue.main.async {
                if let v = found[it.id] { self.selfCheck = .available(v) }
                else { self.selfCheck = note == nil ? .upToDate : .failed }
            }
        }
    }

    func installSelfUpdate() {
        guard case .available(let v) = selfCheck, var it = selfItem else { return }
        it.latest = v
        Actions.confirmAndUpdate([it])
    }
    @Published var syncing = false

    /// 立刻同步社群食譜（不管上次是什麼時候），同步完重新載入清單
    func syncRecipes() {
        guard !syncing else { return }
        syncing = true
        DispatchQueue.global(qos: .userInitiated).async {
            let changed = RecipeSync.syncIfNeeded(force: true)
            DispatchQueue.main.async {
                self.syncing = false
                self.recipeState = RecipeSync.state
                if changed { Store.shared.refresh(checkUpdates: true) }
            }
        }
    }

    @Published var hidden = Prefs.hiddenSources {
        didSet { d.set(hidden.map(\.rawValue).sorted().joined(separator: ","), forKey: "hiddenSources") }
    }

    @Published var disabledChannels = Channel.disabled

    /// 查詢管道的開關；改了之後重新整理清單，讓 App 改用下一個管道
    func channelBinding(_ c: Channel) -> Binding<Bool> {
        Binding(get: { !self.disabledChannels.contains(c) },
                set: { on in
                    if on { self.disabledChannels.remove(c) } else { self.disabledChannels.insert(c) }
                    Channel.disabled = self.disabledChannels
                    Store.shared.refresh(checkUpdates: true)
                })
    }

    /// 沒偵測到項目的來源：開關顯示關閉、不能按；偵測到了就自動打開（除非你自己關掉）
    func binding(for s: Source, present: Bool) -> Binding<Bool> {
        Binding(get: { present && !self.hidden.contains(s) },
                set: { on in if on { self.hidden.remove(s) } else { self.hidden.insert(s) } })
    }
}

struct SettingsView: View {
    @ObservedObject var model: SettingsModel
    @ObservedObject var store = Store.shared
    @ObservedObject var history = UpdateHistory.shared

    private let intervals = [0, 1, 3, 6, 12, 24]

    var body: some View {
        Form {
            Section {
                StylePicker(store: StyleStore.shared)
            } header: {
                Text(L("Style"))
            }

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
                VStack(alignment: .leading, spacing: 3) {
                    PasswordPicker(vault: PasswordVault.shared)
                    Text(L("Used only when an update or uninstall needs it, and passed only to macOS (sudo). If you save it, updates and uninstalls you start can use it without asking."))
                        .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Toggle(L("Use the “stackvane” command in Terminal"), isOn: $model.terminalCommand).disabled(CLI.linkFolder == nil)
                    Text(CLI.linkFolder == nil ? L("Homebrew is not installed. Get it from brew.sh first.") : L("Search, install, update and uninstall from Terminal. Type “stackvane help” to start."))
                        .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }

            Section(L("Update Checks")) {
                Picker(L("Check automatically"), selection: $model.interval) {
                    ForEach(intervals, id: \.self) { h in
                        Text(h == 0 ? L("Off") : h == 1 ? L("Every hour") : L("Every %@ hours", h)).tag(h)
                    }
                }
                Toggle(L("Check when Stackvane starts"), isOn: $model.checkAtLaunch)
                Toggle(L("Notify me when new updates are found"), isOn: $model.notify)
                VStack(alignment: .leading, spacing: 3) {
                    Toggle(L("Automatically install minor updates for developer tools"), isOn: $model.autoUpdate)
                    Text(L("Homebrew command-line packages, npm, pip, uv, Cargo, Go, Rust and VS Code extensions. Apps, major updates and anything that needs your password are never updated automatically."))
                        .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                Toggle(L("Show Homebrew dependencies in the list"), isOn: $model.showDependencies)
                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        Text(L("Community recipes"))
                        Spacer()
                        if model.syncing { ProgressView().controlSize(.small) }
                        Button(L("Sync Now")) { model.syncRecipes() }.controlSize(.small).disabled(model.syncing)
                    }
                    Text(model.recipeState.map { L("%@ recipes from OpenUpdater, last synced %@", String($0.count),
                                                     $0.synced.formatted(date: .abbreviated, time: .shortened)) }
                         ?? L("Not synced yet; using the recipes that come with Stackvane"))
                        .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }

            Section {
                let present = Set(store.availableSources)
                ForEach(Source.allCases, id: \.self) { s in
                    let has = present.contains(s)
                    Toggle(isOn: model.binding(for: s, present: has)) {
                        HStack {
                            rowLabel(s.title, s.symbol)
                            if !has, !store.items.isEmpty {
                                Text(L("None detected")).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .disabled(!has)
                }
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L("Self-made apps folder"))
                        Text(model.selfMadeFolder.isEmpty ? L("Not set") : model.selfMadeFolder)
                            .font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                    }
                    Spacer()
                    if !model.selfMadeFolder.isEmpty { Button(L("Clear")) { model.selfMadeFolder = "" } }
                    Button(L("Choose…")) { model.chooseSelfMadeFolder() }
                }
            } header: {
                Text(L("Sources"))
            } footer: {
                Text(L("Hidden sources are left out of the list, the update count and the menu bar light. Sources with nothing detected stay off and turn on by themselves once something is found."))
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section {
                let used = channelUse
                Text(L("Code hosts")).font(.caption).foregroundStyle(.secondary)
                ForEach(Channel.codeHosts, id: \.self) { c in channelToggle(c, used[c] ?? 0) }
                Text(L("Apps downloaded from the web")).font(.caption).foregroundStyle(.secondary)
                ForEach(Channel.webSources, id: \.self) { c in channelToggle(c, used[c] ?? 0) }
            } header: {
                Text(L("Lookup Channels"))
            } footer: {
                Text(L("Self-made apps and apps downloaded from the web are checked through these, in this order. Their items are listed under the %@ and %@ sources. A channel you turn off is skipped.", Source.selfMade.title, Source.manual.title))
                    .fixedSize(horizontal: false, vertical: true)
            }

            Section {
                let skipped = store.visibleItems.filter { $0.skippedVersion != nil || $0.neverUpdates }.sorted { $0.sortName < $1.sortName }
                if skipped.isEmpty {
                    Text(L("No skipped versions. Right-click an update and choose Skip Version to hide it until a newer one comes out."))
                        .font(.caption).foregroundStyle(.secondary)
                }
                ForEach(skipped) { it in
                    HStack {
                        Text(it.name)
                        Text(it.neverUpdates ? L("Never Show Updates") : "\(it.version) → \(it.skippedVersion ?? "")").font(.system(.caption, design: .monospaced)).foregroundStyle(.secondary)
                        Spacer()
                        Button(L("Stop Skipping")) { Skips.unskip(it.id) }
                    }
                }
            } header: {
                Text(L("Skipped Versions"))
            }

            Section {
                if history.entries.isEmpty {
                    Text(L("Nothing has been updated with Stackvane yet.")).font(.caption).foregroundStyle(.secondary)
                }
                ForEach(history.entries.prefix(30)) { e in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Image(systemName: e.ok ? "checkmark.circle.fill" : "xmark.octagon.fill")
                            .foregroundStyle(e.ok ? .green : .red)
                            .accessibilityLabel(e.ok ? L("Updated") : L("Failed"))
                        VStack(alignment: .leading, spacing: 1) {
                            HStack(spacing: 6) {
                                Text(e.name)
                                Text(e.change)
                                    .font(.system(.caption, design: .monospaced)).foregroundStyle(.secondary)
                            }
                            if let r = e.reason, !e.ok { Text(r).font(.caption).foregroundStyle(.red) }
                        }
                        Spacer()
                        if Uninstaller.canPutBack(e.undo), let u = e.undo {
                            Button(L("Put Back")) { if let j = Uninstaller.putBackJob(u) { Runner.shared.start([j]) } }.controlSize(.small)
                        }
                        Text(e.date.formatted(date: .abbreviated, time: .shortened)).font(.caption).foregroundStyle(.secondary)
                    }
                }
            } header: {
                HStack {
                    Text(L("Update History"))
                    Spacer()
                    if !history.entries.isEmpty {
                        Button(L("Clear History")) { history.clear() }.controlSize(.small)
                    }
                }
            }

            Section(L("Menu Bar Icon")) {
                legend(.upToDate, L("Green: everything is up to date"))
                legend(.updates, L("Red: updates are available"))
                legend(.updating, L("Cyan: updating"))
                legend(.unknown, L("Hollow: checking, or not checked yet"))
            }

            Section(L("Help & Support")) {
                Button(L("Stackvane Help…")) { DocWindow.showHelp() }
                Button(L("Version History…")) { DocWindow.showChangelog() }
                Link(L("Report a Problem…"), destination: About.bugReport)
                HStack {
                    Button(L("Check for Updates…")) { model.checkSelf() }.disabled(model.selfCheck == .checking)
                    Spacer()
                    selfCheckStatus
                }
            }

            Section(L("About Stackvane")) {
                row(L("Version"), Text(About.version).foregroundStyle(.secondary))
                row(L("Author"), Link(About.author, destination: About.authorPage))
                row("GitHub", Link(About.repository.absoluteString.replacingOccurrences(of: "https://", with: ""), destination: About.repository))
                row(L("License"), Text("MIT").foregroundStyle(.secondary))
                VStack(alignment: .leading, spacing: 4) {
                    Text(L("Built with")).font(.caption).foregroundStyle(.secondary)
                    ForEach(About.credits, id: \.name) { c in
                        HStack(spacing: 4) {
                            Link(c.name, destination: c.url)
                            Text("— " + L(c.what)).foregroundStyle(.secondary)
                        }.font(.caption)
                    }
                }
            }
        }
        .formStyle(.grouped)
        // 權限精靈也能打開通知：開關跟著更新
        .onReceive(NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification).receive(on: RunLoop.main)) { _ in
            if model.notify != Notifier.enabled { model.notify = Notifier.enabled }
        }
        .frame(width: 520, height: 640)
    }

    /// 每個查詢管道目前有幾個項目在用
    private var channelUse: [Channel: Int] {
        var m: [Channel: Int] = [:]
        for it in store.items {
            if it.source == .selfMade, let r = it.repo { m[Channel.of(r), default: 0] += 1 }
            if it.source == .manual, let f = it.feed { m[Channel.of(f), default: 0] += 1 }
        }
        return m
    }

    private func channelToggle(_ c: Channel, _ count: Int) -> some View {
        Toggle(isOn: model.channelBinding(c)) {
            HStack {
                rowLabel(c.title, c.symbol)
                if count > 0 { Text(L("In use: %@", count)).font(.caption).foregroundStyle(Theme.cyan) }
            }
        }
    }

    /// 圖示有寬有窄，放進一樣寬的格子裡，後面的名稱才會對齊
    private func rowLabel(_ title: String, _ symbol: String) -> some View {
        Label { Text(title) } icon: { Image(systemName: symbol).frame(width: 22) }
    }

    private func row<V: View>(_ title: String, _ value: V) -> some View {
        HStack { Text(title); Spacer(); value }
    }

    @ViewBuilder private var selfCheckStatus: some View {
        switch model.selfCheck {
        case .idle: EmptyView()
        case .checking: ProgressView().controlSize(.small)
        case .upToDate: Label(L("Stackvane is up to date"), systemImage: "checkmark.circle.fill").foregroundStyle(.green).font(.caption)
        case .failed: Text(L("Couldn't check for updates")).foregroundStyle(.orange).font(.caption)
        case .available(let v):
            Button(L("Update to %@", v)) { model.installSelfUpdate() }.buttonStyle(.borderedProminent).controlSize(.small)
        }
    }

    private func legend(_ s: StatusIcon.State, _ text: String) -> some View {
        HStack(spacing: 10) {
            Image(nsImage: StatusIcon.image(s)).accessibilityHidden(true)
            Text(text)
        }
    }
}

/// 風格選擇：每種風格一張小卡，用它自己的顏色畫出預覽
struct StylePicker: View {
    @ObservedObject var store: StyleStore
    private let cols = [GridItem(.adaptive(minimum: 112), spacing: 10)]

    var body: some View {
        LazyVGrid(columns: cols, spacing: 10) {
            ForEach(UIStyle.allCases) { s in card(s) }
        }
        .padding(.vertical, 4)
        if store.current == .native {
            Text(L("Follows your Mac's light or dark appearance and accent color, like Finder."))
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private func card(_ s: UIStyle) -> some View {
        let p = s.palette
        let on = store.current == s
        return Button { store.current = s } label: {
            VStack(alignment: .leading, spacing: 6) {
                ZStack(alignment: .topLeading) {
                    LinearGradient(colors: [p.bg2, p.bg], startPoint: .top, endPoint: .bottom)
                    VStack(alignment: .leading, spacing: 4) {
                        RoundedRectangle(cornerRadius: 2).fill(p.text.opacity(0.8)).frame(width: 46, height: 5)
                        RoundedRectangle(cornerRadius: 2).fill(p.dim.opacity(0.7)).frame(width: 30, height: 4)
                        HStack(spacing: 4) {
                            Circle().fill(p.accent).frame(width: 9, height: 9)
                            Circle().fill(p.green).frame(width: 9, height: 9)
                            Circle().fill(p.red).frame(width: 9, height: 9)
                            Spacer()
                            RoundedRectangle(cornerRadius: 3).fill(p.accent).frame(width: 22, height: 9)
                        }
                    }
                    .padding(8)
                }
                .frame(height: 52)
                .clipShape(RoundedRectangle(cornerRadius: 7))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(on ? Color.accentColor : Color.secondary.opacity(0.3), lineWidth: on ? 2.5 : 1))
                .environment(\.colorScheme, p.scheme ?? .light)
                HStack(spacing: 4) {
                    if on { Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.accentColor) }
                    Text(s.title).font(.system(size: 11, weight: on ? .semibold : .regular)).lineLimit(1)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
