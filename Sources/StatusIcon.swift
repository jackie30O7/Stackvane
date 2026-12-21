import AppKit

/// 選單列圖示：2×2 的 App 方塊，右上角那格換成狀態燈。
/// 綠燈 = 全部最新，紅燈 = 有更新，青燈 = 正在更新，空心圈 = 還在檢查或尚未檢查。
enum StatusIcon {
    enum State { case unknown, upToDate, updates, updating }

    static func image(_ state: State) -> NSImage {
        let img = NSImage(size: NSSize(width: 17, height: 17), flipped: false) { _ in
            let tile: CGFloat = 6.6, gap: CGFloat = 2.0, x0: CGFloat = 0.9, y0: CGFloat = 0.9
            // 選單列是淺色或深色時，方塊跟著用對應的文字顏色
            NSColor.labelColor.setFill()
            let tiles = [(0, 0), (1, 0), (0, 1)]   // 左下、右下、左上
            for (cx, cy) in tiles {
                let r = NSRect(x: x0 + CGFloat(cx) * (tile + gap), y: y0 + CGFloat(cy) * (tile + gap), width: tile, height: tile)
                NSBezierPath(roundedRect: r, xRadius: 1.8, yRadius: 1.8).fill()
            }
            // 右上：狀態燈
            let d: CGFloat = 6.9
            let c = NSPoint(x: x0 + tile + gap + tile / 2, y: y0 + tile + gap + tile / 2)
            let dot = NSRect(x: c.x - d / 2, y: c.y - d / 2, width: d, height: d)
            switch state {
            case .unknown:
                NSColor.labelColor.setStroke()
                let p = NSBezierPath(ovalIn: dot.insetBy(dx: 0.8, dy: 0.8))
                p.lineWidth = 1.4
                p.stroke()
            case .upToDate:
                NSColor.systemGreen.setFill()
                NSBezierPath(ovalIn: dot).fill()
            case .updates:
                NSColor.systemRed.setFill()
                NSBezierPath(ovalIn: dot).fill()
            case .updating:
                NSColor.systemCyan.setFill()
                NSBezierPath(ovalIn: dot).fill()
            }
            return true
        }
        img.isTemplate = false
        img.accessibilityDescription = L("Stackvane")
        return img
    }
}
