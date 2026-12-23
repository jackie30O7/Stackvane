import Combine
import SwiftUI

@MainActor
final class UninstallModel: ObservableObject {
    enum Phase { case scanning, ready, running, done }

    let item: Item
    let path: String
    let icon: NSImage?      // 先記下來：App 移走後就讀不到了
    @Published private(set) var phase = Phase.scanning
    @Published private(set) var rows: [Uninstaller.Leftover] = []
    @Published private(set) var appSize: Int64?
    @Published var checked = Set<String>()
    @Published private(set) var problem: String?
    @Published private(set) var needsAccess = false     // 有檔案因為權限移不動
    private var bag = Set<AnyCancellable>()

    init(item: Item, path: String) {
        self.item = item
        self.path = path
        icon = Uninstaller.exists(path) ? NSWorkspace.shared.icon(forFile: path) : nil
        Runner.shared.$jobs.receive(on: RunLoop.main).sink { [weak self] _ in self?.follow() }.store(in: &bag)
    }

    var byHomebrew: Bool { item.source == .brewCask }
    var appIsThere: Bool { Uninstaller.exists(path) }
    var isAppRunning: Bool { NSWorkspace.shared.runningApplications.contains { $0.bundleURL?.path == path } }
    var selectedSize: Int64 { (appIsThere ? appSize ?? 0 : 0) + rows.filter { checked.contains($0.path) }.compactMap(\.size).reduce(0, +) }
    /// 在佇列裡、還沒做完
    var isQueued: Bool { Runner.shared.job(for: item.id).map { !$0.status.finished } ?? false }

    func scan() {
        phase = .scanning
        let path = path, items = Store.shared.items
        let token = item.source == .brewCask ? item.key : CaskIndex.lookup(appPath: path, bundleID: item.source == .manual ? item.detail : nil)?.token
        Task.detached(priority: .userInitiated) { [weak self] in      // 視窗關掉就不用再量
            let found = Uninstaller.scan(path: path, installed: items, token: token)
            await MainActor.run { [weak self] in
                guard let self else { return }
                self.rows = found
                self.checked = Set(found.filter { $0.reason == .own }.map(\.path))
                self.phase = .ready
            }
            // 大小慢慢算，不用等
            let app = Uninstaller.size(of: path), all = Uninstaller.canReadPrivateData
            await MainActor.run { [weak self] in self?.appSize = app }
            // 量好的先存著，每 0.2 秒更新畫面一次（檔案可能有好幾千個）
            var sizes: [String: Int64] = [:], shown = Date()
            for (n, f) in found.enumerated() {
                if self == nil { return }
                if all || !Uninstaller.isPrivateData(f.path), let s = Uninstaller.size(of: f.path) { sizes[f.path] = s }
                guard n == found.count - 1 || Date().timeIntervalSince(shown) > 0.2 else { continue }
                let batch = sizes
                sizes = [:]
                shown = Date()
                await MainActor.run { [weak self] in
                    guard let self else { return }
                    var r = self.rows
                    for i in r.indices { if let s = batch[r[i].path] { r[i].size = s } }
                    self.rows = r
                }
            }
        }
    }

    func start() {
        guard phase == .ready, !isQueued else { return }
        let plan = Uninstaller.Plan(app: path, bundleID: item.detail, brew: appIsThere ? BrewRemoval.item(item)?.update?.args : nil,
                                    leftovers: rows.map(\.path).filter(checked.contains))
        guard let job = Uninstaller.job(for: item, plan: plan) else { return }
        problem = nil
        needsAccess = false
        phase = .running
        Runner.shared.start([job])
    }

    /// 跟著佇列的進度走
    private func follow() {
        guard phase == .running, let j = Runner.shared.job(for: item.id), j.status.finished else { return }
        // 移走的不再列；剩下的可以再試一次
        rows.removeAll { !Uninstaller.exists($0.path) }
        switch j.status {
        case .done: phase = .done
        case .failed(let why):
            problem = why
            needsAccess = Runner.shared.job(for: item.id)?.failure == .leftovers
            phase = .ready
        default: phase = .ready
        }
    }
}

/// 解除安裝的確認視窗：列出 App 和它留下的檔案，勾選的才會移走
struct UninstallView: View {
    @ObservedObject var model: UninstallModel
    @ObservedObject var runner = Runner.shared
    var close: () -> Void

    var body: some View {
        ZStack {
            TechBackground()
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    if let i = model.icon { Image(nsImage: i).resizable().frame(width: 44, height: 44) }
                    VStack(alignment: .leading, spacing: 3) {
                        Text(model.item.name).font(.system(size: 17, weight: .semibold))
                        Text("\(model.item.version) · \(model.item.source.title)").font(.system(size: 12)).foregroundStyle(Theme.dim)
                    }
                }
                content.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                footer
            }
            .padding(18)
        }
        .foregroundStyle(Theme.text)
        .frame(minWidth: 560, minHeight: 420)
        .themed()
    }

    @ViewBuilder private var content: some View {
        if model.phase == .scanning {
            HStack(spacing: 8) { ProgressView().controlSize(.small); Text(L("Looking for files it left behind…")).foregroundStyle(Theme.dim) }
                .frame(maxWidth: .infinity).padding(.top, 30)
        } else if model.phase == .done {
            VStack(spacing: 10) {
                Image(systemName: "checkmark.circle.fill").font(.system(size: 34)).foregroundStyle(Theme.green)
                Text(L("Uninstalled.")).font(.system(size: 14, weight: .medium))
            }
            .frame(maxWidth: .infinity).padding(.top, 50)
        } else {
            ScrollView {
                LazyVStack(spacing: 0) {
                    if model.appIsThere { row(model.path, size: model.appSize, reason: .own, fixed: true) }
                    ForEach(model.rows) { row($0.path, size: $0.size, reason: $0.reason, fixed: false) }
                    if model.rows.isEmpty { Text(L("No other files were found.")).foregroundStyle(Theme.dim).padding(16) }
                }
            }
            .panel()
            .disabled(model.phase == .running)
        }
    }

    private func row(_ path: String, size: Int64?, reason: Uninstaller.Leftover.Reason, fixed: Bool) -> some View {
        let name = (path as NSString).lastPathComponent
        return HStack(spacing: 10) {
            Toggle(name, isOn: Binding(get: { fixed || model.checked.contains(path) },
                                       set: { on in if on { model.checked.insert(path) } else { model.checked.remove(path) } }))
                .labelsHidden().toggleStyle(.checkbox).disabled(fixed)
            VStack(alignment: .leading, spacing: 2) {
                Text(name).font(.system(size: 12, weight: .medium)).lineLimit(1).truncationMode(.middle)
                Text(((path as NSString).deletingLastPathComponent as NSString).abbreviatingWithTildeInPath)
                    .font(.system(size: 10)).foregroundStyle(Theme.dim).lineLimit(1).truncationMode(.middle)
                if reason != .own {
                    Text(reason == .shared ? L("Other apps may use this") : L("May not belong to this app")).font(.system(size: 10)).foregroundStyle(Theme.orange)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(size.map { ByteCountFormatter.string(fromByteCount: $0, countStyle: .file) } ?? "—").font(Theme.mono(11)).foregroundStyle(Theme.dim)
            Button { NSWorkspace.shared.selectFile(path, inFileViewerRootedAtPath: "") } label: { Image(systemName: "magnifyingglass") }
                .buttonStyle(.plain).foregroundStyle(Theme.dim).named(L("Show in Finder"))
        }
        .padding(.horizontal, 12).padding(.vertical, 7)
        .help(path)
    }

    @ViewBuilder private var footer: some View {
        if model.phase == .running, let j = runner.job(for: model.item.id) {
            VStack(alignment: .leading, spacing: 6) {
                NeonProgress(value: j.progress, scanning: true)
                Text(j.phase.isEmpty ? L("Queued") : j.phase).font(.system(size: 11)).foregroundStyle(Theme.dim)
            }
        } else if model.phase == .done {
            HStack { Spacer(); Button(L("Close")) { close() }.buttonStyle(NeonButtonStyle()).keyboardShortcut(.defaultAction) }
        } else if model.phase == .ready {
            VStack(alignment: .leading, spacing: 6) {
                if let p = model.problem {
                    Text(p)
                        .foregroundStyle(Theme.red)
                } else {
                    Text(L("The selected files go to the Trash, so you can put them back until you empty it. They can include the app's settings, sign-ins and data."))
                    if model.byHomebrew { Text(L("Homebrew removes the app itself, so the app does not go to the Trash.")) }
                    if model.isAppRunning { Text(L("The app is open and will be quit first.")).foregroundStyle(Theme.orange) }
                }
            }
            .font(.system(size: 11)).foregroundStyle(Theme.dim).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                Text(L("Selected: %@", ByteCountFormatter.string(fromByteCount: model.selectedSize, countStyle: .file))).font(.system(size: 12))
                Spacer()
                if model.needsAccess {
                    Button(L("Open System Settings…")) { Permissions.openFullDiskAccessSettings() }.buttonStyle(NeonButtonStyle())
                }
                Button(L("Cancel")) { close() }.buttonStyle(NeonButtonStyle(color: Theme.dim)).keyboardShortcut(.cancelAction)
                Button(L("Uninstall")) { model.start() }.buttonStyle(NeonButtonStyle(color: Theme.red))
                    .disabled(model.isQueued || !model.appIsThere && model.checked.isEmpty)
            }
        }
    }
}
