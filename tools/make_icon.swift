// 產生主控的 App 圖示：swift tools/make_icon.swift <輸出資料夾>
// 會輸出 icon_1024.png 和 AppIcon.iconset（再用 iconutil 做成 AppIcon.icns）。
// 設計跟選單列圖示同一套：2×2 的 App 方塊，右上角那格是綠色狀態燈。
import AppKit

let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "."

func draw(_ size: CGFloat) -> NSBitmapImageRep {
    let px = Int(size)
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let ctx = NSGraphicsContext.current!.cgContext
    ctx.scaleBy(x: size / 1024, y: size / 1024)

    // 底板：照 macOS 圖示格線，留 100 的邊，圓角 185
    let body = NSRect(x: 100, y: 100, width: 824, height: 824)
    let bodyPath = NSBezierPath(roundedRect: body, xRadius: 185, yRadius: 185)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.35)
    shadow.shadowOffset = NSSize(width: 0, height: -12)
    shadow.shadowBlurRadius = 28
    shadow.set()
    NSColor(red: 0.12, green: 0.18, blue: 0.45, alpha: 1).setFill()
    bodyPath.fill()
    NSGraphicsContext.restoreGraphicsState()

    NSGraphicsContext.saveGraphicsState()
    bodyPath.addClip()
    NSGradient(colors: [NSColor(red: 0.30, green: 0.50, blue: 1.00, alpha: 1),
                        NSColor(red: 0.20, green: 0.27, blue: 0.80, alpha: 1),
                        NSColor(red: 0.11, green: 0.13, blue: 0.42, alpha: 1)])!
        .draw(in: body, angle: -90)
    // 上方一層淡淡的反光
    NSGradient(starting: NSColor.white.withAlphaComponent(0.22), ending: NSColor.white.withAlphaComponent(0))!
        .draw(in: NSRect(x: 100, y: 560, width: 824, height: 364), angle: -90)
    NSGraphicsContext.restoreGraphicsState()

    // 2×2 方塊
    let tile: CGFloat = 248, gap: CGFloat = 64
    let x0 = (1024 - (tile * 2 + gap)) / 2, y0 = x0
    for (cx, cy) in [(0, 0), (1, 0), (0, 1)] {
        let r = NSRect(x: x0 + CGFloat(cx) * (tile + gap), y: y0 + CGFloat(cy) * (tile + gap), width: tile, height: tile)
        let p = NSBezierPath(roundedRect: r, xRadius: 62, yRadius: 62)
        NSGraphicsContext.saveGraphicsState()
        let s = NSShadow()
        s.shadowColor = NSColor.black.withAlphaComponent(0.28)
        s.shadowOffset = NSSize(width: 0, height: -8)
        s.shadowBlurRadius = 18
        s.set()
        NSColor.white.setFill()
        p.fill()
        NSGraphicsContext.restoreGraphicsState()
        NSGradient(starting: NSColor.white, ending: NSColor(red: 0.85, green: 0.89, blue: 0.98, alpha: 1))!
            .draw(in: p, angle: -90)
    }

    // 右上：綠色狀態燈（外圈光暈 + 立體漸層 + 高光）
    let c = NSPoint(x: x0 + tile + gap + tile / 2, y: y0 + tile + gap + tile / 2)
    let glowR: CGFloat = 190
    NSGradient(colors: [NSColor(red: 0.35, green: 1, blue: 0.55, alpha: 0.55), NSColor(red: 0.35, green: 1, blue: 0.55, alpha: 0)])!
        .draw(fromCenter: c, radius: 0, toCenter: c, radius: glowR, options: [])
    let d: CGFloat = 236
    let dot = NSBezierPath(ovalIn: NSRect(x: c.x - d / 2, y: c.y - d / 2, width: d, height: d))
    NSGradient(colors: [NSColor(red: 0.62, green: 1.00, blue: 0.62, alpha: 1),
                        NSColor(red: 0.20, green: 0.84, blue: 0.40, alpha: 1),
                        NSColor(red: 0.06, green: 0.56, blue: 0.26, alpha: 1)])!
        .draw(in: dot, relativeCenterPosition: NSPoint(x: -0.25, y: 0.35))
    let hl = NSBezierPath(ovalIn: NSRect(x: c.x - 70, y: c.y + 30, width: 104, height: 62))
    NSColor.white.withAlphaComponent(0.45).setFill()
    hl.fill()

    NSGraphicsContext.restoreGraphicsState()
    return rep
}

func save(_ rep: NSBitmapImageRep, _ path: String) {
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
}

let fm = FileManager.default
let iconset = out + "/AppIcon.iconset"
try? fm.removeItem(atPath: iconset)
try! fm.createDirectory(atPath: iconset, withIntermediateDirectories: true)
save(draw(1024), out + "/icon_1024.png")
for s in [16, 32, 128, 256, 512] {
    save(draw(CGFloat(s)), "\(iconset)/icon_\(s)x\(s).png")
    save(draw(CGFloat(s * 2)), "\(iconset)/icon_\(s)x\(s)@2x.png")
}
print("ok")
