// 產生 StackPilot 的 App 圖示：swift tools/make_icon.swift <輸出資料夾>
// 會輸出 icon_1024.png 和 AppIcon.iconset（再用 iconutil 做成 AppIcon.icns）。
// 設計：淺藍色漸層底板，三層半透明玻璃「堆疊」（Stack），最上面一個發光的向上箭頭（Pilot）。
import AppKit

let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "."

func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: r / 255, green: g / 255, blue: b / 255, alpha: a)
}

/// 一層「菱形板」：等角視角的圓角方塊
func layerPath(center c: NSPoint, w: CGFloat, h: CGFloat) -> NSBezierPath {
    let p = NSBezierPath()
    let top = NSPoint(x: c.x, y: c.y + h / 2), right = NSPoint(x: c.x + w / 2, y: c.y)
    let bottom = NSPoint(x: c.x, y: c.y - h / 2), left = NSPoint(x: c.x - w / 2, y: c.y)
    let r: CGFloat = 0.16   // 圓角程度
    func lerp(_ a: NSPoint, _ b: NSPoint, _ t: CGFloat) -> NSPoint { NSPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t) }
    let pts = [top, right, bottom, left]
    p.move(to: lerp(pts[0], pts[1], r))
    for i in 0..<4 {
        let a = pts[i], b = pts[(i + 1) % 4], n = pts[(i + 2) % 4]
        p.line(to: lerp(a, b, 1 - r))
        p.curve(to: lerp(b, n, r), controlPoint1: b, controlPoint2: b)
    }
    p.close()
    return p
}

func draw(_ size: CGFloat) -> NSBitmapImageRep {
    let px = Int(size)
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    NSGraphicsContext.current!.cgContext.scaleBy(x: size / 1024, y: size / 1024)

    // 底板：macOS 圖示格線（留 100 邊、圓角 185）
    let body = NSRect(x: 100, y: 100, width: 824, height: 824)
    let bodyPath = NSBezierPath(roundedRect: body, xRadius: 185, yRadius: 185)
    NSGraphicsContext.saveGraphicsState()
    let sh = NSShadow()
    sh.shadowColor = rgb(10, 60, 120, 0.35); sh.shadowOffset = NSSize(width: 0, height: -14); sh.shadowBlurRadius = 30
    sh.set()
    rgb(90, 180, 255).setFill(); bodyPath.fill()
    NSGraphicsContext.restoreGraphicsState()

    NSGraphicsContext.saveGraphicsState()
    bodyPath.addClip()
    NSGradient(colors: [rgb(178, 232, 255), rgb(110, 196, 255), rgb(52, 140, 240)])!.draw(in: body, angle: -90)
    // 左上的光、右下的冷色
    NSGradient(colors: [rgb(255, 255, 255, 0.55), rgb(255, 255, 255, 0)])!
        .draw(fromCenter: NSPoint(x: 260, y: 880), radius: 0, toCenter: NSPoint(x: 260, y: 880), radius: 520, options: [])
    NSGradient(colors: [rgb(40, 90, 230, 0.45), rgb(40, 90, 230, 0)])!
        .draw(fromCenter: NSPoint(x: 860, y: 140), radius: 0, toCenter: NSPoint(x: 860, y: 140), radius: 520, options: [])
    // 細網格線，帶一點科技感
    let grid = NSBezierPath()
    var g: CGFloat = 100
    while g <= 924 { grid.move(to: NSPoint(x: g, y: 100)); grid.line(to: NSPoint(x: g, y: 924))
                     grid.move(to: NSPoint(x: 100, y: g)); grid.line(to: NSPoint(x: 924, y: g)); g += 64 }
    rgb(255, 255, 255, 0.08).setStroke(); grid.lineWidth = 2; grid.stroke()
    NSGraphicsContext.restoreGraphicsState()

    // 三層堆疊（由下往上畫）
    let cx: CGFloat = 512, w: CGFloat = 560, h: CGFloat = 300
    let ys: [CGFloat] = [330, 432, 534]
    for (i, y) in ys.enumerated() {
        let c = NSPoint(x: cx, y: y)
        // 厚度：往下偏移一份深色
        let thick = layerPath(center: NSPoint(x: c.x, y: c.y - 26), w: w, h: h)
        NSGraphicsContext.saveGraphicsState()
        let s = NSShadow(); s.shadowColor = rgb(10, 50, 130, 0.30); s.shadowOffset = NSSize(width: 0, height: -16); s.shadowBlurRadius = 26; s.set()
        rgb(30, 100, 200, i == 2 ? 0.85 : 0.55).setFill(); thick.fill()
        NSGraphicsContext.restoreGraphicsState()
        let top = layerPath(center: c, w: w, h: h)
        let alpha: CGFloat = i == 2 ? 1 : 0.72
        NSGradient(colors: [rgb(255, 255, 255, alpha), rgb(214, 238, 255, alpha)])!.draw(in: top, angle: -90)
        rgb(255, 255, 255, 0.9).setStroke(); top.lineWidth = 4; top.stroke()
    }

    // 最上層：發光的向上箭頭（V 形）
    let tip = NSPoint(x: 512, y: 610)
    let arrow = NSBezierPath()
    arrow.move(to: NSPoint(x: tip.x - 120, y: tip.y - 70))
    arrow.line(to: tip)
    arrow.line(to: NSPoint(x: tip.x + 120, y: tip.y - 70))
    arrow.lineWidth = 46
    arrow.lineCapStyle = .round
    arrow.lineJoinStyle = .round
    NSGraphicsContext.saveGraphicsState()
    let glow = NSShadow(); glow.shadowColor = rgb(0, 200, 255, 0.9); glow.shadowBlurRadius = 30; glow.shadowOffset = .zero; glow.set()
    rgb(20, 150, 255).setStroke(); arrow.stroke()
    NSGraphicsContext.restoreGraphicsState()
    // 箭頭上的亮線
    let shine = arrow.copy() as! NSBezierPath
    shine.lineWidth = 14
    rgb(150, 230, 255, 0.9).setStroke()
    shine.transform(using: AffineTransform(translationByX: 0, byY: 8))
    shine.stroke()

    // 底板上緣的亮邊
    NSGraphicsContext.saveGraphicsState()
    bodyPath.addClip()
    let rim = NSBezierPath(roundedRect: body.insetBy(dx: 3, dy: 3), xRadius: 182, yRadius: 182)
    rim.lineWidth = 6
    rgb(255, 255, 255, 0.45).setStroke(); rim.stroke()
    NSGraphicsContext.restoreGraphicsState()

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
