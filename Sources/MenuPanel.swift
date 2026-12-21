import SwiftUI

/// 點選單列圖示後跳出的科技風面板（取代系統選單）。
struct MenuPanel: View {
    @ObservedObject var store = Store.shared
    @ObservedObject var runner = Runner.shared
    var close: () -> Void

    private var ups: [Item] { store.visibleItems.filter(\.hasUpdate).sorted { $0.sortName < $1.sortName } }
    private var busy: Bool { store.loading || store.checking }
    private static let hhmm: DateFormatter = { let f = DateFormatter(); f.dateFormat = "HH:mm"; return f }()

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            if runner.running || !runner.jobs.isEmpty { progress }
            list
            buttons
            Rectangle().fill(Theme.line).frame(height: 1)
            footer
        }
        .padding(14)
        .frame(width: 360)
        .background(TechBackground())
        .foregroundStyle(Theme.text)
        .preferredColorScheme(.dark)
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 34, height: 34)
            VStack(alignment: .leading, spacing: 1) {
                Text(L("Stackvane")).font(.system(size: 15, weight: .bold))
                HStack(spacing: 6) {
                    PulseDot(color: busy ? Theme.cyan : (store.updateCount > 0 ? Theme.red : Theme.green), pulsing: busy)
                    Text(busy ? L("Checking for updates…")
                         : store.lastChecked == nil ? L("Not checked yet")
                         : store.updateCount > 0 ? L("%@ updates available", store.updateCount) : L("Everything is up to date ✓"))
                        .font(Theme.mono(11)).foregroundStyle(Theme.dim).lineLimit(1)
                }
            }
            Spacer()
            if let d = store.lastChecked, !busy {
                VStack(alignment: .trailing, spacing: 1) {
                    Text(L("Last checked")).font(Theme.mono(9, .semibold)).foregroundStyle(Theme.dim).textCase(.uppercase)
                    Text(Self.hhmm.string(from: d)).font(Theme.mono(13, .bold)).foregroundStyle(Theme.cyan)
                }
            }
        }
    }

    private var progress: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(runner.running ? L("Updating %@ of %@", min(runner.completedCount + 1, runner.jobs.count), runner.jobs.count)
                     : L("Finished: %@ updated, %@ failed", runner.completedCount - runner.failedCount, runner.failedCount))
                    .font(.system(size: 12, weight: .semibold))
                Spacer()
                Text("\(Int(runner.overall * 100))%").font(Theme.mono(12, .bold)).foregroundStyle(Theme.cyan)
            }
            NeonProgress(value: runner.overall, color: runner.running ? Theme.cyan : (runner.failedCount > 0 ? Theme.orange : Theme.green),
                         height: 6, scanning: runner.running)
            if let j = runner.currentJob {
                Text("\(j.item.name) · \(j.phase)").font(Theme.mono(10)).foregroundStyle(Theme.dim).lineLimit(1)
            }
        }
        .padding(10)
        .panel(glow: runner.running ? Theme.cyan : nil)
    }

    @ViewBuilder private var list: some View {
        if ups.isEmpty {
            HStack {
                Spacer()
                VStack(spacing: 6) {
                    Image(systemName: busy ? "antenna.radiowaves.left.and.right" : "checkmark.seal.fill")
                        .font(.system(size: 26)).foregroundStyle(busy ? Theme.cyan : Theme.green)
                        .shadow(color: (busy ? Theme.cyan : Theme.green).opacity(0.7), radius: 8)
                    Text(busy ? L("Checking for updates…") : L("Everything is up to date ✓"))
                        .font(.system(size: 12)).foregroundStyle(Theme.dim)
                }
                Spacer()
            }
            .padding(.vertical, 18)
            .panel()
        } else {
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(ups) { it in row(it) }
                }
            }
            .frame(height: min(CGFloat(ups.count) * 44, 286))
            .panel()
        }
    }

    private func row(_ it: Item) -> some View {
        let job = runner.job(for: it.id)
        return HStack(spacing: 9) {
            Group {
                if let icon = store.icon(for: it) {
                    Image(nsImage: icon).resizable()
                } else {
                    Image(systemName: it.source.symbol).foregroundStyle(it.source.color)
                }
            }
            .frame(width: 22, height: 22)
            VStack(alignment: .leading, spacing: 1) {
                Text(it.name).font(.system(size: 12, weight: .medium)).lineLimit(1)
                HStack(spacing: 4) {
                    Text(it.version).foregroundStyle(Theme.dim)
                    Image(systemName: "arrow.right").font(.system(size: 7)).foregroundStyle(Theme.dim)
                    Text(it.latest ?? "").foregroundStyle(it.isMajorUpdate ? Theme.orange : Theme.green)
                }
                .font(Theme.mono(10)).lineLimit(1)
            }
            Spacer(minLength: 4)
            if let job, job.status == .running {
                NeonProgress(value: job.progress, height: 5, scanning: true).frame(width: 70)
            } else if let job, job.status == .queued {
                Chip(text: L("Queued"))
            } else if let job, job.status == .done {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.green)
            } else if it.source == .macOS {
                Button { Updater.openSoftwareUpdate(); close() } label: { Image(systemName: "arrow.up.forward.app") }
                    .buttonStyle(NeonButtonStyle(color: Theme.orange))
            } else if it.update != nil {
                Button { Actions.updateFromRow(it) } label: { Image(systemName: "arrow.down") }
                    .buttonStyle(NeonButtonStyle(color: it.isMajorUpdate ? Theme.orange : Theme.cyan))
                    .help(L("Update"))
            }
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .frame(height: 44)
    }

    private var buttons: some View {
        HStack(spacing: 8) {
            Button { Actions.confirmAndUpdate(store.updatable) } label: {
                Label(store.updatable.isEmpty ? L("Update All…") : L("Update All (%@)…", store.updatable.count), systemImage: "bolt.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(NeonButtonStyle(color: Theme.green, filled: true))
            .disabled(store.updatable.isEmpty || runner.running)
            Button { store.refresh(checkUpdates: true) } label: { Image(systemName: "arrow.clockwise") }
                .buttonStyle(NeonButtonStyle())
                .disabled(busy || runner.running)
                .help(L("Check for Updates Now"))
        }
    }

    private var footer: some View {
        HStack(spacing: 8) {
            Button { close(); AppDelegate.shared.openWindow() } label: { Label(L("Open Stackvane…"), systemImage: "macwindow") }
                .buttonStyle(NeonButtonStyle(color: Theme.cyan))
            Spacer()
            Button { close(); AppDelegate.shared.openSettings() } label: { Image(systemName: "gearshape") }
                .buttonStyle(NeonButtonStyle(color: Theme.dim)).help(L("Settings…"))
            Button { NSApp.terminate(nil) } label: { Image(systemName: "power") }
                .buttonStyle(NeonButtonStyle(color: Theme.red)).help(L("Quit Stackvane"))
        }
    }
}
