import Combine
import SwiftUI

@MainActor
final class InstallModel: ObservableObject {
    enum Catalog { case loading, ready([BrewPackage]), failed, noBrew }
    enum Taps: Equatable { case idle, loading, items([BrewPackage]), failed }

    @Published var text = ""
    @Published private(set) var catalog = Catalog.loading
    @Published private(set) var results: [BrewPackage] = []
    @Published private(set) var taps = Taps.idle
    @Published var kind = BrewCatalog.Kind.all { didSet { search() } }
    /// 也搜尋 App Store：搜尋文字會傳給 Apple，所以預設關閉
    @Published var withStore = UserDefaults.standard.bool(forKey: "searchAppStore") {
        didSet { UserDefaults.standard.set(withStore, forKey: "searchAppStore"); searchStore() }
    }
    enum StoreState: Equatable { case idle, loading, apps([StoreApp]), noMas, failed }
    @Published private(set) var appStore = StoreState.idle
    /// 作者的其他軟體
    @Published private(set) var byAuthor = Taps.idle
    @Published var expanded: String?
    private var installedBundles = Set<String>()
    private(set) var isOpen = false
    private var bag = Set<AnyCancellable>()
    private var round = 0      // 舊的搜尋比較晚回來時不採用

    init() {
        $text.removeDuplicates().dropFirst()
            .handleEvents(receiveOutput: { [weak self] _ in self?.round += 1; self?.taps = .idle })
            .debounce(for: .milliseconds(200), scheduler: RunLoop.main)
            .sink { [weak self] _ in self?.search() }
            .store(in: &bag)
        // 等輸入停下來才問 App Store，不要每打一個字就傳一次
        $text.removeDuplicates().dropFirst()
            .handleEvents(receiveOutput: { [weak self] _ in self?.appStore = .idle })
            .debounce(for: .milliseconds(800), scheduler: RunLoop.main)
            .sink { [weak self] _ in self?.searchStore() }
            .store(in: &bag)
    }

    var query: BrewCatalog.Query { .init(text) }
    /// 可以找作者的 tap：貼了 GitHub 專案，或輸入「擁有者/tap/名稱」
    var canLookUpTaps: Bool { if case .text = query { false } else { true } }

    func open() {
        guard !isOpen else { return }
        isOpen = true
        reload()
        loadByAuthor()
        // 其他方式裝的同一個 App 也要認得，不要讓使用者重複安裝
        let paths = Store.shared.items.compactMap(\.path).filter { $0.hasSuffix(".app") }
        Task.detached(priority: .userInitiated) {
            let ids = Set(paths.compactMap { (NSDictionary(contentsOfFile: $0 + "/Contents/Info.plist")?["CFBundleIdentifier"] as? String)?.lowercased() })
            await MainActor.run { self.installedBundles = ids; self.objectWillChange.send() }
        }
    }

    func loadByAuthor() {
        guard byAuthor != .loading else { return }
        if case .items = byAuthor { return }
        byAuthor = .loading
        Task.detached(priority: .userInitiated) {
            let f = TapFinder.all(in: About.tap)
            await MainActor.run {
                switch f {
                case .items(let l): self.byAuthor = .items(l.filter { $0.name != "stackvane" }.sorted { $0.title.lowercased() < $1.title.lowercased() })
                case .failed: self.byAuthor = .failed
                }
            }
        }
    }

    func searchStore() {
        guard withStore, isOpen, case .text(let t) = query, t.count > 1 else { appStore = .idle; return }
        appStore = .loading
        let n = round
        Task.detached(priority: .userInitiated) {
            let f = AppStoreSearch.find(t)
            await MainActor.run {
                guard self.round == n, self.isOpen, self.withStore else { return }
                switch f {
                case .apps(let l): self.appStore = .apps(l)
                case .noMas: self.appStore = .noMas
                case .failed: self.appStore = .failed
                }
            }
        }
    }

    /// 要顯示的結果；只看命令列工具時沒有 App Store 的
    var rows: [AppStoreSearch.Row] {
        if withStore, kind != .tools, case .apps(let l) = appStore { return AppStoreSearch.mix(results, l) }
        return results.map(AppStoreSearch.Row.brew)
    }

    func isInstalled(_ p: BrewPackage) -> Bool {
        Store.shared.items.contains { $0.id == p.itemID || p.isApp && ($0.path as NSString?)?.lastPathComponent.lowercased() == p.title.lowercased() + ".app" }
    }
    func isInstalled(_ a: StoreApp) -> Bool {
        Store.shared.items.contains { $0.id == a.itemID } || installedBundles.contains(a.bundleID.lowercased())
    }

    /// 關窗後把目錄從記憶體放掉
    func close() { isOpen = false; round += 1; catalog = .loading; results = []; taps = .idle; appStore = .idle; expanded = nil }

    func reload() {
        guard Shell.which("brew") != nil else { catalog = .noBrew; return }
        catalog = .loading
        Task.detached(priority: .userInitiated) {
            let list = BrewCatalog.load()
            await MainActor.run {
                guard self.isOpen else { return }
                self.catalog = list.map { .ready($0) } ?? .failed
                self.search()
            }
        }
    }

    func search() {
        guard case .ready(let list) = catalog else { results = []; return }
        let q = query, n = round, k = kind
        Task.detached(priority: .userInitiated) {
            let r = BrewCatalog.search(list, q, kind: k)
            await MainActor.run { if self.round == n, self.isOpen, self.kind == k { self.results = r } }
        }
    }

    func lookUpTaps() {
        guard canLookUpTaps, results.isEmpty, taps != .loading else { return }
        taps = .loading
        let q = query, n = round
        Task.detached(priority: .userInitiated) {
            let f = TapFinder.find(q)
            await MainActor.run {
                guard self.round == n, self.isOpen else { return }
                switch f {
                case .items(let l): self.taps = .items(l)
                case .failed: self.taps = .failed
                }
            }
        }
    }
}

/// 安裝軟體：搜尋 Homebrew 官方庫（可以加上 App Store）、貼上 GitHub 網址，或找作者自己的 tap
struct InstallView: View {
    @ObservedObject var model: InstallModel
    @ObservedObject var store = Store.shared
    @ObservedObject var runner = Runner.shared
    @ObservedObject var setup = HomebrewSetup.shared

    var body: some View {
        ZStack {
            TechBackground()
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass").foregroundStyle(Theme.dim)
                    TextField(L("Name or GitHub address"), text: $model.text)
                        .textFieldStyle(.plain)
                        .onSubmit { model.lookUpTaps() }
                        .accessibilityLabel(L("Name or GitHub address"))
                    if !model.text.isEmpty {
                        Button { model.text = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.dim) }
                            .buttonStyle(.plain).named(L("Clear"))
                    }
                }
                .padding(.horizontal, 10).padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 8).fill(Theme.well))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.line, lineWidth: 1))
                HStack(spacing: 12) {
                    Picker("", selection: $model.kind) {
                        Text(L("All")).tag(BrewCatalog.Kind.all)
                        Text(L("Apps")).tag(BrewCatalog.Kind.apps)
                        Text(L("Command Line Tools")).tag(BrewCatalog.Kind.tools)
                    }
                    .pickerStyle(.segmented).labelsHidden().fixedSize()
                    Spacer(minLength: 0)
                    Toggle(L("Also search the App Store"), isOn: $model.withStore)
                        .toggleStyle(.checkbox).font(.system(size: 12)).lineLimit(1).minimumScaleFactor(0.7)
                        .help(L("When this is on, your search text is sent to Apple."))
                }
                content
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
            .padding(18)
        }
        .foregroundStyle(Theme.text)
        .frame(minWidth: 520, minHeight: 380)
        .themed()
    }

    private var blank: Bool { model.text.trimmingCharacters(in: .whitespaces).isEmpty }

    @ViewBuilder private var content: some View {
        switch model.catalog {
        // 還沒輸入時顯示作者的軟體，不用等目錄載入
        case .loading where blank, .failed where blank, .ready where blank: ScrollView { LazyVStack(spacing: 0) { authorSection } }.panel()
        case .loading: waiting(L("Loading the Homebrew catalog…"))
        case .noBrew:
            VStack(spacing: 14) {
                message(L("Homebrew installs and updates most apps and tools. Stackvane can download its official installer for you."))
                HomebrewSetupButton()
            }
            .padding(20).panel()
            .onChange(of: setup.installed) { _, on in if on { model.reload(); model.loadByAuthor() } }
        case .failed:
            VStack(spacing: 10) {
                message(L("The Homebrew catalog could not be loaded. Check your internet connection and try again."))
                Button(L("Check Again")) { model.reload() }.buttonStyle(NeonButtonStyle())
            }
        case .ready:
            ScrollView {
                let rows = model.rows
                LazyVStack(spacing: 0) {
                    storeStatus
                    ForEach(rows) { r in
                        switch r {
                        case .brew(let p): row(p)
                        case .store(let a): row(a)
                        }
                    }
                    if model.canLookUpTaps, rows.isEmpty { tapSection } else if rows.isEmpty, model.text.count > 1, model.appStore != .loading {
                        message(L("Nothing matches “%@”", model.text)).padding(.top, 20)
                    }
                }
            }
            .panel()
        }
    }

    /// 還沒輸入時：Stackvane 作者的其他軟體
    @ViewBuilder private var authorSection: some View {
        Text(L("More from the author of Stackvane")).font(Theme.mono(10, .semibold)).foregroundStyle(Theme.dim).textCase(.uppercase)
            .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 14).padding(.top, 12).padding(.bottom, 4)
            .accessibilityAddTraits(.isHeader)
        switch model.byAuthor {
        case .items(let l): ForEach(l) { row($0) }
        case .failed:
            VStack(spacing: 10) {
                message(L("Could not ask GitHub. Try again later."))
                Button(L("Check Again")) { model.loadByAuthor() }.buttonStyle(NeonButtonStyle())
            }.padding(16)
        default: waiting(L("Checking…"))
        }
    }

    @ViewBuilder private var storeStatus: some View {
        if model.withStore, model.kind != .tools {
            switch model.appStore {
            case .loading: waiting(L("Searching the App Store…")).padding(.bottom, 8)
            case .failed: message(L("Could not search the App Store. Try again later.")).padding(10)
            case .noMas:
                VStack(spacing: 8) {
                    message(L("Searching the App Store needs mas, a free command-line tool."))
                    Button(L("Install “%@”", "mas")) { Actions.confirmInstall(BrewPackage(name: "mas", isApp: false, title: "mas", desc: "Mac App Store command-line interface", version: "", homepage: "https://github.com/mas-cli/mas")) }
                        .buttonStyle(NeonButtonStyle())
                }.padding(10)
            case .idle, .apps: EmptyView()
            }
        }
    }

    /// 官方庫沒有時才找作者的 tap
    @ViewBuilder private var tapSection: some View {
        if case .items(let list) = model.taps, !list.isEmpty { ForEach(list) { row($0) } } else { tapStatus.padding(16) }
    }

    private var tapStatus: some View {
        VStack(spacing: 10) {
            switch model.taps {
            case .idle:
                Button(L("Look for the author's own tap")) { model.lookUpTaps() }.buttonStyle(NeonButtonStyle())
            case .loading: waiting(L("Checking…"))
            case .failed: message(L("Could not ask GitHub. Try again later."))
            case .items(let list) where list.isEmpty:
                message(L("The author has no tap for this. You can download it from the project's releases page instead."))
                if case .repo(let r) = model.query, let u = URL(string: CodeRepo.github(r).releasesPage) {
                    Button(L("Open Releases Page")) { NSWorkspace.shared.open(u) }.buttonStyle(NeonButtonStyle())
                }
            case .items: EmptyView()
            }
        }
    }

    private func waiting(_ s: String) -> some View {
        HStack(spacing: 8) { ProgressView().controlSize(.small); Text(s).foregroundStyle(Theme.dim) }
            .frame(maxWidth: .infinity).padding(.top, 20)
    }

    private func message(_ s: String) -> some View {
        Text(s).foregroundStyle(Theme.dim).multilineTextAlignment(.center).frame(maxWidth: .infinity)
    }

    private func row(_ p: BrewPackage) -> some View {
        VStack(alignment: .leading, spacing: 8) {
        HStack(spacing: 12) {
            Image(systemName: p.source.symbol).font(.system(size: 13, weight: .semibold)).foregroundStyle(p.source.color).frame(width: 24)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(p.title).font(.system(size: 13, weight: .medium)).lineLimit(1).layoutPriority(1)
                    Text(p.version).font(Theme.mono(11)).foregroundStyle(Theme.dim).lineLimit(1)
                    Chip(text: p.tap ?? p.source.title, color: p.tap == nil ? p.source.color : Theme.orange)
                }
                Text(p.desc.isEmpty ? p.fullName : p.desc).font(.system(size: 11)).foregroundStyle(Theme.dim).lineLimit(2)
                if case .failed(let why)? = runner.job(for: p.itemID)?.status {
                    Text(why).font(.system(size: 11)).foregroundStyle(Theme.red).lineLimit(3)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            action(p)
        }
        if model.expanded == p.id { details(p) }
        }
        .padding(.horizontal, 14).padding(.vertical, 9)
        .contentShape(Rectangle())
        .onTapGesture { toggle(p.id) }
        .accessibilityElement(children: .combine)
        .accessibilityAction(named: L("Details")) { toggle(p.id) }
    }

    private func toggle(_ id: String) { model.expanded = model.expanded == id ? nil : id }

    /// 點一下展開的詳細資料
    private func details(_ p: BrewPackage) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(p.fullName).font(Theme.mono(11)).textSelection(.enabled)
            if let h = p.url.flatMap({ URL(string: $0)?.host }) { Text(L("Downloads from: %@", h)) }
            if let n = p.installs { Text(L("Installs in the last 30 days: %@", n.formatted())) }
            if let h = p.homepage, Shell.isWebURL(h), let u = URL(string: h) { Link(L("Open Website"), destination: u) }
        }
        .font(.system(size: 11)).foregroundStyle(Theme.dim).padding(.leading, 36)
    }

    private func row(_ a: StoreApp) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                AsyncImage(url: a.icon.flatMap(URL.init)) { $0.resizable() } placeholder: { Image(systemName: Source.appStore.symbol).foregroundStyle(Source.appStore.color) }
                    .frame(width: 24, height: 24)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(a.name).font(.system(size: 13, weight: .medium)).lineLimit(1).layoutPriority(1)
                        Text(a.version).font(Theme.mono(11)).foregroundStyle(Theme.dim).lineLimit(1)
                        Chip(text: "App Store", color: Source.appStore.color)
                    }
                    Text([a.priceText, a.seller].filter { !$0.isEmpty }.joined(separator: " · ")).font(.system(size: 11)).foregroundStyle(Theme.dim).lineLimit(1)
                    if case .failed(let why)? = runner.job(for: a.itemID)?.status {
                        Text(why).font(.system(size: 11)).foregroundStyle(Theme.red).lineLimit(6).fixedSize(horizontal: false, vertical: true)
                        if let u = a.storeURL { Button(L("Open in App Store")) { NSWorkspace.shared.open(u) }.buttonStyle(.link).font(.system(size: 11)) }
                    } else if runner.job(for: a.itemID)?.status == .running {
                        Text(L("Apple may ask for Touch ID or your Apple Account password. That window can be hidden behind others.")).font(.system(size: 11)).foregroundStyle(Theme.dim).lineLimit(3).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                action(a)
            }
            if model.expanded == a.itemID {
                VStack(alignment: .leading, spacing: 4) {
                    Text(a.desc).lineLimit(8)
                    if let u = a.storeURL { Button(L("Open in App Store")) { NSWorkspace.shared.open(u) }.buttonStyle(.link) }
                }
                .font(.system(size: 11)).foregroundStyle(Theme.dim).padding(.leading, 36)
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 9)
        .contentShape(Rectangle())
        .onTapGesture { toggle(a.itemID) }
        .accessibilityElement(children: .combine)
        .accessibilityAction(named: L("Details")) { toggle(a.itemID) }
    }

    @ViewBuilder private func action(_ a: StoreApp) -> some View {
        if let j = runner.job(for: a.itemID), !j.status.finished {
            NeonProgress(value: j.progress, height: 5, scanning: true).frame(width: 80)
        } else if model.isInstalled(a) || runner.job(for: a.itemID)?.status == .done {
            installedLabel
        } else if let v = a.minimumMacOS, Version.newer(v, than: Self.macOS) {
            Text(L("Needs macOS %@ or later", v)).font(.system(size: 11)).foregroundStyle(Theme.dim)
        } else if a.isFree {
            Button(L("Install")) { Actions.confirmInstall(a) }.buttonStyle(NeonButtonStyle())
        } else if let u = a.storeURL {
            Button(L("Open in App Store")) { NSWorkspace.shared.open(u) }.buttonStyle(NeonButtonStyle())     // 付費的由使用者自己購買
        }
    }

    private static let macOS: String = {
        let v = ProcessInfo.processInfo.operatingSystemVersion
        return "\(v.majorVersion).\(v.minorVersion).\(v.patchVersion)"
    }()

    private var installedLabel: some View {
        Label(L("Installed"), systemImage: "checkmark.circle.fill").font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.green)
    }

    @ViewBuilder private func action(_ p: BrewPackage) -> some View {
        if let j = runner.job(for: p.itemID), !j.status.finished {
            NeonProgress(value: j.progress, height: 5, scanning: true).frame(width: 80)
        } else if model.isInstalled(p) {
            installedLabel
        } else {
            Button(L("Install")) { Actions.confirmInstall(p) }.buttonStyle(NeonButtonStyle())
        }
    }
}

/// 安裝 Homebrew 的按鈕和進度；權限精靈和安裝視窗共用
struct HomebrewSetupButton: View {
    @ObservedObject var setup = HomebrewSetup.shared

    var body: some View {
        VStack(spacing: 8) {
            switch setup.phase {
            case .downloading(let v): NeonProgress(value: v, height: 5, scanning: true).frame(width: 150).accessibilityLabel(L("Downloading…"))
            case .checking: HStack(spacing: 6) { ProgressView().controlSize(.small); Text(L("Checking…")) }
            case .waiting: note(L("Follow the steps in the installer window. Stackvane notices when Homebrew is ready."), Theme.cyan)
            case .failed(let why): note(why, Theme.red); button
            case .idle: button
            }
            if !HomebrewSetup.supported { note(L("Homebrew's installer needs Apple silicon and macOS 15 or later. On this Mac, follow the steps on brew.sh."), Theme.dim) }
        }
        .font(.system(size: 12))
    }

    private var button: some View {
        Button(HomebrewSetup.supported ? L("Install Homebrew…") : "brew.sh") { setup.start() }
            .buttonStyle(NeonButtonStyle(color: Theme.cyan, filled: true))
    }
    private func note(_ s: String, _ c: Color) -> some View {
        Text(s).font(.system(size: 11)).foregroundStyle(c).multilineTextAlignment(.center).frame(maxWidth: 260).fixedSize(horizontal: false, vertical: true)
    }
}
