import SwiftUI

/// Stackvane 的科技風主題：深色底、細格線、霓虹強調色、等寬數字。
enum Theme {
    static let bg = Color(red: 0.035, green: 0.050, blue: 0.090)
    static let bg2 = Color(red: 0.055, green: 0.075, blue: 0.130)
    static let panel = Color(red: 0.070, green: 0.095, blue: 0.160).opacity(0.85)
    static let line = Color(red: 0.35, green: 0.75, blue: 1.0).opacity(0.14)
    static let text = Color(red: 0.88, green: 0.93, blue: 1.0)
    static let dim = Color(red: 0.52, green: 0.60, blue: 0.74)
    static let cyan = Color(red: 0.13, green: 0.83, blue: 0.93)
    static let green = Color(red: 0.20, green: 0.90, blue: 0.55)
    static let red = Color(red: 1.00, green: 0.36, blue: 0.40)
    static let orange = Color(red: 1.00, green: 0.66, blue: 0.25)
    static let purple = Color(red: 0.65, green: 0.55, blue: 1.00)

    static func mono(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }
}

/// 背景：深色漸層 + 細格線 + 左上角淡淡的光暈
struct TechBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Theme.bg2, Theme.bg], startPoint: .top, endPoint: .bottom)
            Canvas { ctx, size in
                let step: CGFloat = 28
                var p = Path()
                var x: CGFloat = 0
                while x < size.width { p.move(to: CGPoint(x: x, y: 0)); p.addLine(to: CGPoint(x: x, y: size.height)); x += step }
                var y: CGFloat = 0
                while y < size.height { p.move(to: CGPoint(x: 0, y: y)); p.addLine(to: CGPoint(x: size.width, y: y)); y += step }
                ctx.stroke(p, with: .color(Theme.cyan.opacity(0.035)), lineWidth: 1)
            }
            RadialGradient(colors: [Theme.cyan.opacity(0.10), .clear], center: .topLeading, startRadius: 0, endRadius: 600)
            RadialGradient(colors: [Theme.purple.opacity(0.08), .clear], center: .bottomTrailing, startRadius: 0, endRadius: 700)
        }
        .ignoresSafeArea()
    }
}

/// 半透明面板：細亮框 + 深底
struct PanelStyle: ViewModifier {
    var glow: Color? = nil
    func body(content: Content) -> some View {
        content
            .background(RoundedRectangle(cornerRadius: 12).fill(Theme.panel))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(glow?.opacity(0.45) ?? Theme.line, lineWidth: 1))
            .shadow(color: (glow ?? .clear).opacity(0.25), radius: 12)
    }
}

extension View {
    func panel(glow: Color? = nil) -> some View { modifier(PanelStyle(glow: glow)) }
}

/// 發光按鈕
struct NeonButtonStyle: ButtonStyle {
    var color: Color = Theme.cyan
    var filled = false
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .semibold))
            .padding(.horizontal, 12).padding(.vertical, 6)
            .foregroundStyle(filled ? Theme.bg : color)
            .background(RoundedRectangle(cornerRadius: 7).fill(filled ? color : color.opacity(configuration.isPressed ? 0.25 : 0.10)))
            .overlay(RoundedRectangle(cornerRadius: 7).stroke(color.opacity(0.7), lineWidth: 1))
            .shadow(color: color.opacity(enabled ? (filled ? 0.55 : 0.25) : 0), radius: filled ? 10 : 5)
            .opacity(enabled ? 1 : 0.35)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
    }
}

/// 進度條：value 0…1；indeterminate 時顯示來回掃描的光條
struct NeonProgress: View {
    var value: Double
    var color: Color = Theme.cyan
    var height: CGFloat = 6
    var scanning = false

    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.07))
                Capsule()
                    .fill(LinearGradient(colors: [color.opacity(0.55), color], startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(height, g.size.width * min(max(value, 0), 1)))
                    .shadow(color: color.opacity(0.8), radius: 4)
                if scanning {
                    TimelineView(.animation) { t in
                        let phase = t.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.6) / 1.6
                        Capsule()
                            .fill(LinearGradient(colors: [.clear, .white.opacity(0.55), .clear], startPoint: .leading, endPoint: .trailing))
                            .frame(width: 40)
                            .offset(x: (g.size.width + 40) * phase - 40)
                    }
                    .clipShape(Capsule())
                }
            }
        }
        .frame(height: height)
        .animation(.easeOut(duration: 0.35), value: value)
    }
}

/// 小標籤（來源、狀態）
struct Chip: View {
    var text: String
    var color: Color = Theme.dim
    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .medium))
            .lineLimit(1)
            .padding(.horizontal, 7).padding(.vertical, 2)
            .foregroundStyle(color)
            .background(Capsule().fill(color.opacity(0.12)))
            .overlay(Capsule().stroke(color.opacity(0.35), lineWidth: 0.8))
    }
}

/// 會呼吸的狀態燈
struct PulseDot: View {
    var color: Color
    var pulsing = false
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !pulsing)) { t in
            let s = pulsing ? 0.5 + 0.5 * sin(t.date.timeIntervalSinceReferenceDate * 4) : 1
            Circle().fill(color)
                .frame(width: 8, height: 8)
                .shadow(color: color.opacity(0.9), radius: 3 + 4 * s)
                .opacity(0.65 + 0.35 * s)
        }
    }
}

extension Source {
    var color: Color {
        switch group {
        case .apps: self == .appStore ? Theme.cyan : self == .selfMade ? Theme.purple : Color(red: 0.45, green: 0.70, blue: 1.0)
        case .dev: Theme.green
        case .system: Theme.orange
        }
    }
}
