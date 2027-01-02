import Combine
import SwiftUI

@MainActor
final class UninstallModel: ObservableObject {
    enum Phase { case scanning, ready, running, done, restoring, restored }

    let item: Item
    let path: String
    let icon: NSImage?      // 先記下來：App 移走後就讀不到了
    @Published private(set) var phase = Phase.scanning
    @Published private(set) var rows: [Uninstaller.Leftover] = []
    @Published private(set) var appSize: Int64?
    @Published var checked = Set<String>()
    @Published private(set) var problem: String?
    @Published private(set) var undo: String?           // 這次解除安裝的紀錄編號
    @Published private(set) var accessOff = false       // 沒有「完全取用磁碟」，而且有檔案需要它
    private let pending: PendingUninstall?
    private var declined = Set<String>(), wanted = Set<String>()
    private var watcher: Timer?
    private var bag = Set<AnyCancellable>()

    /// 接續之前中斷的
    var isResumed: Bool { pending?.confirmed == true && !appIsThere }

    init(item: Item, path: String, pending: PendingUninstall? = nil) {
        self.pending = pending
        declined = Set(pending?.declined ?? [])
        wanted = Set(pending?.leftovers ?? [])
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

    /// 打開視窗後開始：新的先找檔案，中斷的接著做
    func begin() {
        guard let p = pending, p.next() == .carryOn else { return scan() }
        rows = p.leftovers.filter(Uninstaller.exists).map { .init(path: $0, reason: .own) }
        checked = Set(rows.map(\.path))
        undo = p.record
        phase = .ready
        checkAccess(failed: true)
        if !accessOff { start() }
    }

    /// 需要「完全取用磁碟」卻沒有打開時提醒，並等使用者打開
    private func checkAccess(failed: Bool = false) {
        accessOff = !Uninstaller.canReadPrivateData && (failed || rows.contains { Uninstaller.isPrivateData($0.path) })
        watcher?.invalidate()
        watcher = nil
        guard accessOff else { return }
        watcher = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] t in
            MainActor.assumeIsolated {
                guard let self else { t.invalidate(); return }
                guard self.phase == .ready, Uninstaller.canReadPrivateData else { return }
                t.invalidate()
                self.accessOff = false
                // 已經確認過、只差權限的直接做完；還沒開始的重新檢查檔案
                if self.appIsThere { self.noteChoices(); self.scan() } else { self.start() }
            }
        }
    }

    private func noteChoices() {
        declined = Set(rows.filter(\.preselected).map(\.path)).subtracting(checked)
        wanted = checked
    }

    private func remember(confirmed: Bool) {
        noteChoices()
        var p = PendingUninstall(path: path, name: item.name, source: item.source.rawValue, key: item.key, version: item.version, bundleID: item.detail,
                                 leftovers: rows.map(\.path).filter(checked.contains), declined: declined.sorted(), confirmed: confirmed)
        p.removed = !appIsThere
        p.record = undo
        p.save()
    }

    /// 打開權限頁。macOS 可能會要求重新打開 Stackvane，先記下做到哪裡
    func openAccessSettings() {
        remember(confirmed: !appIsThere)
        Permissions.openFullDiskAccessSettings()
    }

    /// 使用者決定不繼續
    func discard() { if phase != .running { PendingUninstall.drop(path) } }

    /// 視窗關掉了：還沒確認過的不用記
    func closed() {
        watcher?.invalidate()
        watcher = nil
        if PendingUninstall.all().first(where: { $0.path == path })?.confirmed == false { PendingUninstall.drop(path) }
    }

    func scan() {
        phase = .scanning
        let path = path, items = Store.shared.items
        let token = item.source == .brewCask ? item.key : CaskIndex.lookup(appPath: path, bundleID: item.source == .manual ? item.detail : nil)?.token
        Task.detached(priority: .userInitiated) { [weak self] in      // 視窗關掉就不用再量
            let found = Uninstaller.scan(path: path, installed: items, token: token)
            await MainActor.run { [weak self] in
                guard let self else { return }
                self.rows = found.filter(\.keep) + found.filter { $0.unchecked != nil } + found.filter { $0.data == .none }      // 重要資料放最前面，不用捲動就看得到
                self.checked = Set(found.filter { $0.preselected && !self.declined.contains($0.path) || self.wanted.contains($0.path) }.map(\.path))
                self.phase = .ready
                self.checkAccess()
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
                                    leftovers: rows.map(\.path).filter(checked.contains), record: appIsThere ? nil : undo)
        remember(confirmed: true)
        guard let job = Uninstaller.job(for: item, plan: plan) else { return }
        problem = nil
        phase = .running
        Runner.shared.start([job])
    }

    /// 從垃圾桶放回去
    func putBack() {
        guard phase == .done, let undo, let j = Uninstaller.putBackJob(undo) else { return }
        problem = nil
        phase = .restoring
        Runner.shared.start([j])
    }

    /// 跟著佇列的進度走
    private func follow() {
        if phase == .restoring, let undo, let j = Runner.shared.job(for: Uninstaller.putBackJobID(undo)), j.status.finished {
            if case .failed(let why) = j.status { problem = why }
            phase = j.status == .done ? .restored : .done
            return
        }
        guard phase == .running, let j = Runner.shared.job(for: item.id), j.status.finished else { return }
        undo = j.undo ?? undo
        // 移走的不再列；剩下的可以再試一次
        rows.removeAll { !Uninstaller.exists($0.path) }
        switch j.status {
        case .done: phase = .done
        case .failed(let why):
            problem = why
            phase = .ready
            checkAccess(failed: j.failure == .leftovers)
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
                if model.phase == .ready, model.accessOff { accessBanner }
                content.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                footer
            }
            .padding(18)
        }
        .foregroundStyle(Theme.text)
        .frame(minWidth: 560, minHeight: 420)
        .themed()
    }

    private var accessBanner: some View {
        HStack(spacing: 12) {
            Image(systemName: "lock.shield").font(.system(size: 18, weight: .semibold)).foregroundStyle(Theme.orange).accessibilityHidden(true)
            Text(L("Full Disk Access is off, so some files can't be checked or removed. Turn it on first. If Stackvane has to reopen, it continues from here."))
                .font(.system(size: 12)).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            Button(L("Open System Settings…")) { model.openAccessSettings() }.buttonStyle(NeonButtonStyle(color: Theme.cyan, filled: true))
        }
        .padding(12)
        .panel()
    }

    @ViewBuilder private var content: some View {
        if model.phase == .scanning {
            HStack(spacing: 8) { ProgressView().controlSize(.small); Text(L("Looking for files it left behind…")).foregroundStyle(Theme.dim) }
                .frame(maxWidth: .infinity).padding(.top, 30)
        } else if model.phase == .restoring || model.phase == .restored {
            VStack(spacing: 10) {
                if model.phase == .restoring { ProgressView().controlSize(.small); Text(L("Putting back…")).foregroundStyle(Theme.dim) }
                else {
                    Image(systemName: "arrow.uturn.backward.circle.fill").font(.system(size: 34)).foregroundStyle(Theme.green)
                    Text(L("Put back")).font(.system(size: 14, weight: .medium))
                }
            }
            .frame(maxWidth: .infinity).padding(.top, 50)
        } else if model.phase == .done {
            VStack(spacing: 10) {
                Image(systemName: "checkmark.circle.fill").font(.system(size: 34)).foregroundStyle(Theme.green)
                Text(L("Uninstalled.")).font(.system(size: 14, weight: .medium))
                if let p = model.problem { Text(p).font(.system(size: 12)).foregroundStyle(Theme.red).multilineTextAlignment(.center) }
                else if model.undo != nil {
                    Text(model.byHomebrew ? L("Its files can be put back until you empty the Trash. Homebrew removed the app itself; install it again to get it back.")
                                          : L("Everything can be put back until you empty the Trash. You can also do this later in Settings › Update History."))
                        .font(.system(size: 12)).foregroundStyle(Theme.dim).multilineTextAlignment(.center).frame(maxWidth: 400)
                }
            }
            .frame(maxWidth: .infinity).padding(.top, 50)
        } else {
            ScrollView {
                LazyVStack(spacing: 0) {
                    if model.appIsThere { row(.init(path: model.path, reason: .own, size: model.appSize), fixed: true) }
                    ForEach(model.rows) { row($0, fixed: false) }
                    if model.rows.isEmpty { Text(L("No other files were found.")).foregroundStyle(Theme.dim).padding(16) }
                }
            }
            .panel()
            .disabled(model.phase == .running)
        }
    }

    private func row(_ f: Uninstaller.Leftover, fixed: Bool) -> some View {
        let path = f.path, reason = f.reason, size = f.size, name = f.title
        return HStack(spacing: 10) {
            Toggle(name, isOn: Binding(get: { fixed || model.checked.contains(path) },
                                       set: { on in if on { model.checked.insert(path) } else { model.checked.remove(path) } }))
                .labelsHidden().toggleStyle(.checkbox).disabled(fixed)
            VStack(alignment: .leading, spacing: 2) {
                Text(name).font(.system(size: 12, weight: .medium)).lineLimit(1).truncationMode(.middle)
                Text(((path as NSString).deletingLastPathComponent as NSString).abbreviatingWithTildeInPath)
                    .font(.system(size: 10)).foregroundStyle(Theme.dim).lineLimit(1).truncationMode(.middle)
                if !fixed, !model.isResumed { Text(f.why.text).font(.system(size: 10)).foregroundStyle(Theme.dim) }
                if f.keep { Text(L("May hold data that exists only on this Mac, such as messages, bookmarks or projects")).font(.system(size: 10)).foregroundStyle(Theme.orange) }
                if let why = f.unchecked { Text(why).font(.system(size: 10)).foregroundStyle(Theme.orange) }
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
        } else if model.phase == .done || model.phase == .restored {
            HStack {
                Spacer()
                if model.phase == .done, model.undo != nil { Button(L("Put Back")) { model.putBack() }.buttonStyle(NeonButtonStyle(color: Theme.dim)) }
                Button(L("Close")) { close() }.buttonStyle(NeonButtonStyle()).keyboardShortcut(.defaultAction)
            }
        } else if model.phase == .ready {
            VStack(alignment: .leading, spacing: 6) {
                if let p = model.problem {
                    Text(p)
                        .foregroundStyle(Theme.red)
                } else {
                    if model.isResumed { Text(L("Continuing the uninstall that was interrupted")).foregroundStyle(Theme.orange) }
                    Text(L("The selected files go to the Trash, so you can put them back until you empty it. They can include the app's settings, sign-ins and data."))
                    if model.byHomebrew { Text(L("Homebrew removes the app itself, so the app does not go to the Trash.")) }
                    if model.isAppRunning { Text(L("The app is open and will be quit first.")).foregroundStyle(Theme.orange) }
                }
            }
            .font(.system(size: 11)).foregroundStyle(Theme.dim).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                Text(L("Selected: %@", ByteCountFormatter.string(fromByteCount: model.selectedSize, countStyle: .file))).font(.system(size: 12))
                Spacer()
                Button(model.appIsThere ? L("Cancel") : L("Keep These Files")) { model.discard(); close() }.buttonStyle(NeonButtonStyle(color: Theme.dim)).keyboardShortcut(.cancelAction)
                Button(L("Uninstall")) { model.start() }.buttonStyle(NeonButtonStyle(color: Theme.red))
                    .disabled(model.isQueued || !model.appIsThere && model.checked.isEmpty)
            }
        }
    }
}
