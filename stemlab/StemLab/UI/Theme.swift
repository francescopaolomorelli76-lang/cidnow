import SwiftUI

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }
}

enum Theme {
    static let bgTop = Color(hex: 0x0B1020)
    static let bgBottom = Color(hex: 0x111A26)
    static let card = Color.white.opacity(0.045)
    static let cardStrong = Color.white.opacity(0.08)
    static let stroke = Color.white.opacity(0.09)
    static let textDim = Color.white.opacity(0.6)
    static let cyan = Color(hex: 0x7FDBFF)
    static let mint = Color(hex: 0x9CF2C0)
    static let coral = Color(hex: 0xFF8A65)
    static let gold = Color(hex: 0xF5C77E)

    static let accent = LinearGradient(colors: [cyan, mint], startPoint: .leading, endPoint: .trailing)
    static let warm = LinearGradient(colors: [coral, gold], startPoint: .leading, endPoint: .trailing)
}

extension StemKind {
    var color: Color {
        switch self {
        case .vocals: return Color(hex: 0xFF9E6B)
        case .drums: return Color(hex: 0x56CCF2)
        case .bass: return Color(hex: 0x6FEDB0)
        case .guitar: return Color(hex: 0x8C9EFF)
        case .piano: return Color(hex: 0xC792EA)
        case .other: return Color(hex: 0x4DD0C4)
        case .instrumental: return Color(hex: 0x82B1FF)
        case .click: return Color(hex: 0xF5C77E)
        }
    }
}

struct AppBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Theme.bgTop, Theme.bgBottom], startPoint: .top, endPoint: .bottom)
            RadialGradient(colors: [Theme.cyan.opacity(0.10), .clear], center: .topLeading, startRadius: 0, endRadius: 520)
            RadialGradient(colors: [Theme.coral.opacity(0.07), .clear], center: .bottomTrailing, startRadius: 0, endRadius: 480)
        }
        .ignoresSafeArea()
    }
}

struct CardModifier: ViewModifier {
    var padding: CGFloat = 16
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Theme.stroke))
    }
}

extension View {
    func card(padding: CGFloat = 16) -> some View { modifier(CardModifier(padding: padding)) }
}

/// Pulsante a pillola usato per preset e filtri.
struct Chip: View {
    let title: String
    var systemImage: String? = nil
    var selected = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let systemImage { Image(systemName: systemImage).font(.caption) }
                Text(title).font(.subheadline.weight(.medium))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .foregroundStyle(selected ? Color.black : Color.white)
            .background {
                if selected {
                    Capsule().fill(Theme.accent)
                } else {
                    Capsule().fill(Theme.card).overlay(Capsule().strokeBorder(Theme.stroke))
                }
            }
        }
        .buttonStyle(.plain)
    }
}

/// Etichetta informativa (tonalità, BPM…).
struct Badge: View {
    let text: String
    var color: Color = .white
    var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .foregroundStyle(color)
            .background(Capsule().fill(color.opacity(0.12)))
            .overlay(Capsule().strokeBorder(color.opacity(0.25)))
    }
}

struct GradientButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.black)
            .padding(.vertical, 14)
            .padding(.horizontal, 22)
            .frame(maxWidth: .infinity)
            .background(Capsule().fill(Theme.accent))
            .opacity(configuration.isPressed ? 0.8 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }
}

/// Forma d'onda a barre, con parte già suonata evidenziata e regione di loop.
struct WaveformView: View {
    let peaks: [Float]
    let color: Color
    var progress: Double
    var loop: ClosedRange<Double>? = nil
    var dimmed = false

    var body: some View {
        Canvas { ctx, size in
            if let loop {
                let x0 = size.width * loop.lowerBound, x1 = size.width * loop.upperBound
                ctx.fill(Path(CGRect(x: x0, y: 0, width: max(1, x1 - x0), height: size.height)),
                         with: .color(Theme.gold.opacity(0.10)))
            }
            guard !peaks.isEmpty else { return }
            let barCount = max(1, Int(size.width / 2.5))
            let barWidth = size.width / CGFloat(barCount)
            let mid = size.height / 2
            let played = color.opacity(dimmed ? 0.35 : 1)
            let rest = color.opacity(dimmed ? 0.15 : 0.38)
            for b in 0..<barCount {
                let lo = b * peaks.count / barCount
                let hi = max(lo + 1, (b + 1) * peaks.count / barCount)
                var v: Float = 0
                for i in lo..<min(hi, peaks.count) { v = max(v, peaks[i]) }
                let amp = CGFloat(sqrt(Double(v))) // compressione visiva
                let h = max(1.5, amp * (size.height - 4))
                let x = CGFloat(b) * barWidth
                let rect = CGRect(x: x, y: mid - h / 2, width: max(1, barWidth - 1), height: h)
                let isPlayed = Double(b) / Double(barCount) < progress
                ctx.fill(Path(roundedRect: rect, cornerRadius: 1), with: .color(isPlayed ? played : rest))
            }
        }
    }
}
