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
    private(set) var isOpen = false
    private var bag = Set<AnyCancellable>()
    private var round = 0      // 舊的搜尋比較晚回來時不採用

    init() {
        $text.removeDuplicates().dropFirst()
            .handleEvents(receiveOutput: { [weak self] _ in self?.round += 1; self?.taps = .idle })
            .debounce(for: .milliseconds(200), scheduler: RunLoop.main)
            .sink { [weak self] _ in self?.search() }
            .store(in: &bag)
    }

    var query: BrewCatalog.Query { .init(text) }
    /// 可以找作者的 tap：貼了 GitHub 專案，或輸入「擁有者/tap/名稱」
    var canLookUpTaps: Bool { if case .text = query { false } else { true } }

    func open() {
        guard !isOpen else { return }
        isOpen = true
        reload()
    }

    /// 關窗後把目錄從記憶體放掉
    func close() { isOpen = false; round += 1; catalog = .loading; results = []; taps = .idle }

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
        let q = query, n = round
        Task.detached(priority: .userInitiated) {
            let r = BrewCatalog.search(list, q)
            await MainActor.run { if self.round == n, self.isOpen { self.results = r } }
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

/// 用 Homebrew 安裝軟體：搜尋官方庫、貼上 GitHub 網址，或找作者自己的 tap
struct InstallView: View {
    @ObservedObject var model: InstallModel
    @ObservedObject var store = Store.shared
    @ObservedObject var runner = Runner.shared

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
                content
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
            .padding(18)
        }
        .foregroundStyle(Theme.text)
        .frame(minWidth: 520, minHeight: 380)
        .themed()
    }

    @ViewBuilder private var content: some View {
        switch model.catalog {
        case .loading: waiting(L("Loading the Homebrew catalog…"))
        case .noBrew:
            message(L("Homebrew is not installed. Get it from brew.sh first."))
            Button("brew.sh") { NSWorkspace.shared.open(URL(string: "https://brew.sh")!) }.buttonStyle(NeonButtonStyle())
        case .failed:
            VStack(spacing: 10) {
                message(L("The Homebrew catalog could not be loaded. Check your internet connection and try again."))
                Button(L("Check Again")) { model.reload() }.buttonStyle(NeonButtonStyle())
            }
        case .ready:
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(model.results) { row($0) }
                    if model.canLookUpTaps, model.results.isEmpty { tapSection } else if model.results.isEmpty, model.text.count > 1 {
                        message(L("Nothing matches “%@”", model.text)).padding(.top, 20)
                    }
                }
            }
            .panel()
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
        .padding(.horizontal, 14).padding(.vertical, 9)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func action(_ p: BrewPackage) -> some View {
        if let j = runner.job(for: p.itemID), !j.status.finished {
            NeonProgress(value: j.progress, height: 5, scanning: true).frame(width: 80)
        } else if store.items.contains(where: { $0.id == p.itemID }) {
            Label(L("Installed"), systemImage: "checkmark.circle.fill").font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.green)
        } else {
            Button(L("Install")) { Actions.confirmInstall(p) }.buttonStyle(NeonButtonStyle())
        }
    }
}
