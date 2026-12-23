import AppKit
import Combine
import SwiftUI

/// 無邊框面板預設不能成為焦點視窗；改成可以，鍵盤和失焦關閉才正常
final class KeyPanel: NSPanel {
    var onEscape: (() -> Void)?
    override var canBecomeKey: Bool { true }
    /// 按 Esc（在搜尋框裡也一樣）就關掉面板
    override func cancelOperation(_ sender: Any?) { onEscape?() }
}

/// 選單列圖示下方的浮動面板。
/// 不用系統的 NSPopover：它在內容長大時會算錯位置，跑出螢幕上緣。
/// 這裡自己算位置：貼在圖示正下方、左右和上下都限制在螢幕可用範圍內，內容變了就重算。
@MainActor
final class PanelController: NSObject, NSWindowDelegate {
    private let panel: KeyPanel

    func applyStyle() { panel.appearance = Theme.palette.appearance }
    private let host: NSHostingView<AnyView>
    private weak var button: NSStatusBarButton?
    private var monitor: Any?
    private var keyMonitor: Any?
    private var bag = Set<AnyCancellable>()

    var isShown: Bool { panel.isVisible }
    var contentView: NSView { host }

    init(button: NSStatusBarButton?) {
        self.button = button
        panel = KeyPanel(contentRect: NSRect(x: 0, y: 0, width: 360, height: 400),
                        styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        host = NSHostingView(rootView: AnyView(EmptyView()))
        super.init()
        panel.isFloatingPanel = true
        panel.level = .popUpMenu
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.appearance = Theme.palette.appearance
        panel.delegate = self
        // Esc：有選取時先取消選取，再按一次才關掉面板
        panel.onEscape = { [weak self] in
            if PanelState.shared.selected != nil { PanelState.shared.selected = nil } else { self?.close() }
        }
        host.rootView = AnyView(
            MenuPanel(close: { [weak self] in self?.close() })
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Theme.cyan.opacity(0.25), lineWidth: 1))
        )
        panel.contentView = host

        // 內容變了（清單載入、開始更新）就重新算大小和位置
        Store.shared.objectWillChange.merge(with: Runner.shared.objectWillChange)
            .debounce(for: .milliseconds(30), scheduler: RunLoop.main)
            .sink { [weak self] in if self?.isShown == true { self?.reposition() } }   // 沒打開時不用算
            .store(in: &bag)
    }

    /// 點選單列圖示：開著就關、關著就開。
    /// 點圖示時，「點面板以外就關掉」可能先把面板關了，這時圖示的動作不能再把它打開
    func toggle() {
        if isShown { close(); return }
        if Date().timeIntervalSince(lastClosed) < 0.4 && mouseOnButton { return }
        show()
    }

    private var lastClosed = Date.distantPast

    /// 滑鼠是不是在選單列圖示上
    private var mouseOnButton: Bool {
        guard let b = button, let w = b.window else { return false }
        return w.convertToScreen(b.convert(b.bounds, to: nil)).insetBy(dx: -2, dy: -2).contains(NSEvent.mouseLocation)
    }

    func show() {
        if let m = monitor { NSEvent.removeMonitor(m); monitor = nil }
        if let m = keyMonitor { NSEvent.removeMonitor(m); keyMonitor = nil }
        reposition()
        panel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        Log.debug("panel frame \(panel.frame) screen \(panel.screen?.visibleFrame ?? .zero)")
        // ↑ ↓ 選擇項目、Return 更新選到的項目（游標在搜尋框裡也可以）
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .rightMouseDown]) { [weak self] e in
            guard let self, e.window === self.panel else { return e }
            // 右鍵：先選取滑鼠下的那一列，再交給右鍵選單
            if e.type == .rightMouseDown {
                // 視窗座標（左下為原點）換成 SwiftUI 座標（左上為原點）
                if let v = self.panel.contentView {
                    let p = v.convert(e.locationInWindow, from: nil)
                    let top = CGPoint(x: p.x, y: v.isFlipped ? p.y : v.bounds.height - p.y)
                    if let id = PanelState.shared.row(at: top) { PanelState.shared.selected = id }
                }
                return e
            }
            // 注音等輸入法正在選字時，方向鍵和 Return 交給輸入法
            if let tv = self.panel.firstResponder as? NSTextView, tv.hasMarkedText() { return e }
            if !e.modifierFlags.intersection([.command, .option, .control]).isEmpty { return e }
            switch e.keyCode {
            case 125: PanelState.shared.move(1); return nil          // ↓
            case 126: PanelState.shared.move(-1); return nil         // ↑
            case 36, 76:                                              // Return、數字鍵盤 Enter
                return PanelState.shared.activate(close: { self.close() }) ? nil : e
            default: return e
            }
        }
        // 點面板以外的地方就關掉
        monitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor in
                guard let self, !self.mouseOnButton else { return }   // 點的是圖示本身：交給 toggle
                self.close()
            }
        }
    }

    func close() {
        defer {
            if let m = monitor { NSEvent.removeMonitor(m); monitor = nil }
            if let m = keyMonitor { NSEvent.removeMonitor(m); keyMonitor = nil }
        }
        guard panel.isVisible else { return }
        lastClosed = Date()
        panel.orderOut(nil)
        PanelState.shared.query = ""   // 下次打開從完整清單開始
        PanelState.shared.selected = nil
        if let m = monitor { NSEvent.removeMonitor(m); monitor = nil }
        if let m = keyMonitor { NSEvent.removeMonitor(m); keyMonitor = nil }
    }

    func windowDidResignKey(_ n: Notification) {
        // 點到選單列圖示本身時，按鈕的 action 會處理開關，這裡不重複關
        if mouseOnButton { return }
        close()
    }

    /// 貼在選單列圖示正下方，並限制在螢幕可用範圍內
    private func reposition() {
        guard let b = button, let bw = b.window else { return }
        let anchor = bw.convertToScreen(b.convert(b.bounds, to: nil))
        let screen = bw.screen ?? NSScreen.main
        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        host.layoutSubtreeIfNeeded()
        var size = host.fittingSize
        size.width = 360
        size.height = min(size.height, visible.height - 12)
        var x = anchor.midX - size.width / 2
        x = min(max(x, visible.minX + 6), visible.maxX - size.width - 6)
        let top = min(anchor.minY - 6, visible.maxY - 6)          // 不超過選單列下緣
        let y = max(top - size.height, visible.minY + 6)
        panel.setFrame(NSRect(x: x, y: y, width: size.width, height: size.height), display: true)
    }
}
