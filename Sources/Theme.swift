import SwiftUI
import AppKit

/// 介面風格。預設「原生」：跟 Finder 一樣，顏色跟著系統的淺色／深色模式和強調色。
enum UIStyle: String, CaseIterable, Identifiable {
    case native, cyberTide, crimsonCore, sakuraSoda, cottonSky, obsidian, parthenon, matchaLatte, sunsetDrive
    var id: String { rawValue }

    var title: String {
        switch self {
        case .native: L("Native")
        case .cyberTide: L("Cyber Tide")
        case .crimsonCore: L("Crimson Core")
        case .sakuraSoda: L("Sakura Soda")
        case .cottonSky: L("Cotton Sky")
        case .obsidian: L("Obsidian")
        case .parthenon: L("Parthenon")
        case .matchaLatte: L("Matcha Latte")
        case .sunsetDrive: L("Sunset Drive")
        }
    }

    var palette: Palette {
        switch self {
        case .native: .native
        case .cyberTide: .cyberTide
        case .crimsonCore: .crimsonCore
        case .sakuraSoda: .sakuraSoda
        case .cottonSky: .cottonSky
        case .obsidian: .obsidian
        case .parthenon: .parthenon
        case .matchaLatte: .matchaLatte
        case .sunsetDrive: .sunsetDrive
        }
    }
}

/// 一種風格的全部顏色與質感
struct Palette {
    enum Mode { case system, light, dark }
    var mode: Mode
    var bg, bg2, panel, line, text, dim, accent, green, red, orange, purple, blue: Color
    var greenFill: Color? = nil   // 綠色按鈕的底色；沒指定就用 green
    var onAccent, well, stripe: Color
    var grid = false            // 背景細格線
    var glow: Double = 0        // 光暈、發光的強度（0 = 不發光）
    var radius: CGFloat = 12    // 面板圓角
    var design: Font.Design = .default   // 數字用的字型
    var sun: Color? = nil       // 底部的夕陽光暈

    var scheme: ColorScheme? { mode == .system ? nil : mode == .dark ? .dark : .light }
    var appearance: NSAppearance? {
        mode == .system ? nil : NSAppearance(named: mode == .dark ? .darkAqua : .aqua)
    }

    private static func c(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) -> Color {
        Color(red: r, green: g, blue: b).opacity(a)
    }

    /// 系統顏色在淺色模式當文字太淡（白底上的系統綠只有 2.2:1），淺色模式改用同色調的深色
    private static func readable(_ system: NSColor, _ r: Double, _ g: Double, _ b: Double) -> Color {
        Color(nsColor: NSColor(name: nil) {
            $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? system : NSColor(srgbRed: r, green: g, blue: b, alpha: 1)
        })
    }

    /// 原生：全部用系統顏色，跟著淺色／深色模式和強調色變
    static let native = Palette(
        mode: .system,
        bg: Color(nsColor: .windowBackgroundColor), bg2: Color(nsColor: .windowBackgroundColor),
        panel: Color(nsColor: .controlBackgroundColor), line: Color(nsColor: .separatorColor),
        text: Color(nsColor: .labelColor), dim: readable(.secondaryLabelColor, 0.42, 0.42, 0.44),
        accent: Color(nsColor: .controlAccentColor), green: readable(.systemGreen, 0.08, 0.49, 0.20), red: readable(.systemRed, 0.80, 0.13, 0.12),
        orange: readable(.systemOrange, 0.68, 0.36, 0.0), purple: readable(.systemPurple, 0.56, 0.22, 0.75),
        blue: readable(.systemBlue, 0.0, 0.40, 0.85), greenFill: Color(red: 0.08, green: 0.49, blue: 0.20),
        onAccent: .white, well: Color(nsColor: .textBackgroundColor), stripe: Color(nsColor: .labelColor).opacity(0.03),
        radius: 8)

    /// 電光藍潮：深藍底、細格線、霓虹青（原本的科技風）
    static let cyberTide = Palette(
        mode: .dark, bg: c(0.035, 0.050, 0.090), bg2: c(0.055, 0.075, 0.130), panel: c(0.070, 0.095, 0.160, 0.85),
        line: c(0.35, 0.75, 1.0, 0.14), text: c(0.88, 0.93, 1.0), dim: c(0.52, 0.60, 0.74),
        accent: c(0.13, 0.83, 0.93), green: c(0.20, 0.90, 0.55), red: c(1.00, 0.36, 0.40), orange: c(1.00, 0.66, 0.25),
        purple: c(0.65, 0.55, 1.00), blue: c(0.45, 0.70, 1.0), onAccent: c(0.035, 0.050, 0.090),
        well: c(0, 0, 0, 0.35), stripe: c(1, 1, 1, 0.02), grid: true, glow: 1, design: .monospaced)

    /// 赤紅核心：深酒紅底、紅色霓虹
    static let crimsonCore = Palette(
        mode: .dark, bg: c(0.070, 0.028, 0.038), bg2: c(0.115, 0.040, 0.058), panel: c(0.150, 0.055, 0.075, 0.85),
        line: c(1.0, 0.35, 0.42, 0.16), text: c(1.0, 0.92, 0.93), dim: c(0.76, 0.56, 0.59),
        accent: c(1.0, 0.27, 0.36), green: c(0.30, 0.90, 0.58), red: c(1.0, 0.45, 0.70), orange: c(1.0, 0.70, 0.30),
        purple: c(0.88, 0.48, 1.0), blue: c(1.0, 0.55, 0.50), onAccent: c(0.07, 0.02, 0.03),
        well: c(0, 0, 0, 0.35), stripe: c(1, 1, 1, 0.02), grid: true, glow: 1, design: .monospaced)

    /// 櫻花汽水：淡粉底、圓潤字體、柔和光暈
    static let sakuraSoda = Palette(
        mode: .light, bg: c(1.0, 0.93, 0.96), bg2: c(1.0, 0.98, 0.99), panel: c(1, 1, 1, 0.78),
        line: c(0.95, 0.45, 0.65, 0.28), text: c(0.36, 0.15, 0.26), dim: c(0.58, 0.40, 0.49),
        accent: c(0.82, 0.18, 0.47), green: c(0.16, 0.51, 0.36), red: c(0.80, 0.25, 0.36), orange: c(0.70, 0.34, 0.05),
        purple: c(0.54, 0.36, 0.75), blue: c(0.34, 0.44, 0.72), onAccent: .white,
        well: c(1, 1, 1, 0.75), stripe: c(0.95, 0.45, 0.65, 0.04), glow: 0.45, radius: 16, design: .rounded)

    /// 棉花糖天空：淡藍底、圓潤字體
    static let cottonSky = Palette(
        mode: .light, bg: c(0.91, 0.96, 1.0), bg2: c(0.98, 0.99, 1.0), panel: c(1, 1, 1, 0.78),
        line: c(0.40, 0.65, 0.95, 0.28), text: c(0.14, 0.24, 0.40), dim: c(0.38, 0.46, 0.58),
        accent: c(0.08, 0.43, 0.84), green: c(0.16, 0.51, 0.40), red: c(0.76, 0.30, 0.37), orange: c(0.70, 0.34, 0.05),
        purple: c(0.48, 0.39, 0.78), blue: c(0.21, 0.48, 0.64), onAccent: .white,
        well: c(1, 1, 1, 0.75), stripe: c(0.40, 0.65, 0.95, 0.04), glow: 0.45, radius: 16, design: .rounded)

    /// 黑曜石：冷灰單色、不發光、俐落
    static let obsidian = Palette(
        mode: .dark, bg: c(0.055, 0.057, 0.065), bg2: c(0.085, 0.088, 0.098), panel: c(0.115, 0.118, 0.130, 0.92),
        line: c(1, 1, 1, 0.09), text: c(0.92, 0.93, 0.94), dim: c(0.54, 0.56, 0.59),
        accent: c(0.80, 0.84, 0.90), green: c(0.55, 0.84, 0.66), red: c(0.94, 0.42, 0.42), orange: c(0.93, 0.74, 0.42),
        purple: c(0.70, 0.70, 0.86), blue: c(0.62, 0.72, 0.86), onAccent: c(0.055, 0.057, 0.065),
        well: c(0, 0, 0, 0.40), stripe: c(1, 1, 1, 0.025), radius: 6, design: .monospaced)

    /// 帕德嫩：大理石白、愛琴海藍、金色細線、襯線數字
    static let parthenon = Palette(
        mode: .light, bg: c(0.95, 0.94, 0.91), bg2: c(0.99, 0.985, 0.97), panel: c(1, 1, 1, 0.72),
        line: c(0.72, 0.60, 0.38, 0.35), text: c(0.13, 0.17, 0.28), dim: c(0.44, 0.44, 0.48),
        accent: c(0.12, 0.36, 0.62), green: c(0.28, 0.49, 0.30), red: c(0.70, 0.26, 0.20), orange: c(0.57, 0.42, 0.14),
        purple: c(0.45, 0.30, 0.52), blue: c(0.20, 0.45, 0.70), onAccent: .white,
        well: c(1, 1, 1, 0.70), stripe: c(0.72, 0.60, 0.38, 0.05), radius: 6, design: .serif)

    /// 抹茶拿鐵：奶油白底、抹茶綠、圓潤字體，溫暖療癒
    static let matchaLatte = Palette(
        mode: .light, bg: c(0.925, 0.945, 0.885), bg2: c(0.985, 0.980, 0.950), panel: c(1, 1, 0.98, 0.80),
        line: c(0.42, 0.58, 0.32, 0.26), text: c(0.20, 0.26, 0.16), dim: c(0.42, 0.47, 0.38),
        accent: c(0.33, 0.49, 0.25), green: c(0.19, 0.50, 0.43), red: c(0.73, 0.33, 0.27), orange: c(0.61, 0.41, 0.18),
        purple: c(0.52, 0.41, 0.61), blue: c(0.30, 0.47, 0.59), onAccent: .white,
        well: c(1, 1, 0.97, 0.75), stripe: c(0.42, 0.58, 0.32, 0.05), glow: 0.3, radius: 14, design: .rounded)

    /// 夕陽公路：80 年代復古合成波，深紫夜空、桃紅霓虹、底部夕陽
    static let sunsetDrive = Palette(
        mode: .dark, bg: c(0.075, 0.035, 0.140), bg2: c(0.150, 0.060, 0.230), panel: c(0.160, 0.075, 0.250, 0.82),
        line: c(1.0, 0.42, 0.78, 0.18), text: c(1.0, 0.94, 0.98), dim: c(0.74, 0.62, 0.84),
        accent: c(1.0, 0.40, 0.76), green: c(0.30, 0.95, 0.75), red: c(1.0, 0.38, 0.42), orange: c(1.0, 0.66, 0.30),
        purple: c(0.62, 0.50, 1.0), blue: c(0.35, 0.85, 1.0), onAccent: c(0.10, 0.03, 0.16),
        well: c(0, 0, 0, 0.32), stripe: c(1, 1, 1, 0.025), grid: true, glow: 1, design: .monospaced,
        sun: c(1.0, 0.55, 0.30))
}

/// 目前用的風格；改了之後所有視窗重畫
@MainActor
final class StyleStore: ObservableObject {
    static let shared = StyleStore()
    @Published var current: UIStyle = UIStyle(rawValue: UserDefaults.standard.string(forKey: "uiStyle") ?? "") ?? .native {
        didSet {
            UserDefaults.standard.set(current.rawValue, forKey: "uiStyle")
            Theme.palette = current.palette
            NotificationCenter.default.post(name: .styleDidChange, object: nil)
        }
    }
}

extension Notification.Name {
    static let styleDidChange = Notification.Name("styleDidChange")
}

/// 介面用的顏色：一律來自目前的風格
enum Theme {
    nonisolated(unsafe) static var palette: Palette =
        (UIStyle(rawValue: UserDefaults.standard.string(forKey: "uiStyle") ?? "") ?? .native).palette
    static var bg: Color { palette.bg }
    static var bg2: Color { palette.bg2 }
    static var panel: Color { palette.panel }
    static var line: Color { palette.line }
    static var text: Color { palette.text }
    static var dim: Color { palette.dim }
    static var cyan: Color { palette.accent }     // 主要強調色（名字沿用原本的科技風）
    static var green: Color { palette.green }
    static var red: Color { palette.red }
    static var orange: Color { palette.orange }
    static var purple: Color { palette.purple }
    static var blue: Color { palette.blue }
    static var onAccent: Color { palette.onAccent }
    static var well: Color { palette.well }
    static var stripe: Color { palette.stripe }
    static var glow: Double { palette.glow }
    static var radius: CGFloat { palette.radius }

    static func mono(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: palette.design).monospacedDigit()
    }

    /// NSWindow 用的背景色和外觀
    static var windowBackground: NSColor { NSColor(palette.bg) }
}

/// 套用目前的風格：深淺色模式，風格一換就整個重畫
struct Themed: ViewModifier {
    @ObservedObject private var style = StyleStore.shared
    func body(content: Content) -> some View {
        content
            .id(style.current)
            .preferredColorScheme(style.current.palette.scheme)
    }
}

extension View {
    func themed() -> some View { modifier(Themed()) }
}

/// 背景：漸層，科技風格再加細格線和光暈
struct TechBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Theme.bg2, Theme.bg], startPoint: .top, endPoint: .bottom)
            if Theme.palette.grid {
                Canvas { ctx, size in
                    let step: CGFloat = 28
                    var p = Path()
                    var x: CGFloat = 0
                    while x < size.width { p.move(to: CGPoint(x: x, y: 0)); p.addLine(to: CGPoint(x: x, y: size.height)); x += step }
                    var y: CGFloat = 0
                    while y < size.height { p.move(to: CGPoint(x: 0, y: y)); p.addLine(to: CGPoint(x: size.width, y: y)); y += step }
                    ctx.stroke(p, with: .color(Theme.cyan.opacity(0.035)), lineWidth: 1)
                }
            }
            if let sun = Theme.palette.sun {
                RadialGradient(colors: [sun.opacity(0.22), Theme.cyan.opacity(0.08), .clear], center: .bottom, startRadius: 0, endRadius: 520)
            }
            if Theme.glow > 0 {
                RadialGradient(colors: [Theme.cyan.opacity(0.10 * Theme.glow), .clear], center: .topLeading, startRadius: 0, endRadius: 600)
                RadialGradient(colors: [Theme.purple.opacity(0.08 * Theme.glow), .clear], center: .bottomTrailing, startRadius: 0, endRadius: 700)
            }
        }
        .ignoresSafeArea()
    }
}

/// 半透明面板：細亮框 + 深底
struct PanelStyle: ViewModifier {
    var glow: Color? = nil
    func body(content: Content) -> some View {
        content
            .background(RoundedRectangle(cornerRadius: Theme.radius).fill(Theme.panel))
            .overlay(RoundedRectangle(cornerRadius: Theme.radius).stroke(glow?.opacity(0.45) ?? Theme.line, lineWidth: 1))
            .shadow(color: (glow ?? .clear).opacity(0.25 * Theme.glow), radius: 12)
    }
}

extension View {
    func panel(glow: Color? = nil) -> some View { modifier(PanelStyle(glow: glow)) }

    /// 只有圖示的按鈕：滑鼠停留時的說明，同時也是旁白（VoiceOver）唸的名稱
    func named(_ text: String) -> some View { help(text).accessibilityLabel(text) }
    /// 旁白先唸這是屬於哪一項的按鈕（好幾個按鈕都叫「已啟用」時才分得出來），再唸按鈕原本的名稱
    @ViewBuilder func named(for owner: String) -> some View {
        if #available(macOS 15, *) { accessibilityLabel { label in Text(owner); label } } else { accessibilityHint(owner) }
    }
}

/// 發光按鈕
struct NeonButtonStyle: ButtonStyle {
    var color: Color = Theme.cyan
    var filled = false
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .semibold))
            .lineLimit(2).minimumScaleFactor(0.75)   // 德文、俄文等較長的文字：最多兩行，放不下就縮小
            .padding(.horizontal, 12).padding(.vertical, 6)
            .foregroundStyle(filled ? Theme.onAccent : color)
            .background(RoundedRectangle(cornerRadius: 7).fill(filled ? (color == Theme.green ? Theme.palette.greenFill ?? color : color) : color.opacity(configuration.isPressed ? 0.25 : 0.10)))
            .overlay(RoundedRectangle(cornerRadius: 7).stroke(color.opacity(0.7), lineWidth: 1))
            .shadow(color: color.opacity(enabled ? (filled ? 0.55 : 0.25) * Theme.glow : 0), radius: filled ? 10 : 5)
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.text.opacity(0.08))
                Capsule()
                    .fill(LinearGradient(colors: [color.opacity(0.55), color], startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(height, g.size.width * min(max(value, 0), 1)))
                    .shadow(color: color.opacity(0.8 * Theme.glow), radius: 4)
                if scanning && !reduceMotion {
                    TimelineView(.animation(minimumInterval: 1 / 30)) { t in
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
        .animation(reduceMotion ? nil : .easeOut(duration: 0.35), value: value)
        .accessibilityElement()
        .accessibilityLabel(L("Update"))
        .accessibilityValue("\(Int(min(max(value, 0), 1) * 100))%")
    }
}

/// 小標籤（來源、狀態）
struct Chip: View {
    var text: String
    var color: Color = Theme.dim
    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .medium))
            .lineLimit(1).minimumScaleFactor(0.75)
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        let pulsing = pulsing && !reduceMotion
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !pulsing)) { t in
            let s = pulsing ? 0.5 + 0.5 * sin(t.date.timeIntervalSinceReferenceDate * 4) : 1
            Circle().fill(color)
                .frame(width: 8, height: 8)
                .shadow(color: color.opacity(0.9 * max(Theme.glow, 0.3)), radius: 3 + 4 * s)
                .opacity(0.65 + 0.35 * s)
        }
        .accessibilityHidden(true)   // 旁邊一定有文字說明
    }
}

extension Source {
    var color: Color {
        switch group {
        case .apps: self == .appStore ? Theme.cyan : self == .selfMade ? Theme.purple : Theme.blue
        case .dev: Theme.green
        case .system: Theme.orange
        }
    }
}
