import SwiftUI
import UIKit

// MARK: - Renk paleti

enum AppTheme: String, CaseIterable, Identifiable {
    case zumrut, lacivert, bordo, kahve, zeytin

    var id: String { rawValue }

    var label: String {
        switch self {
        case .zumrut: return "Zümrüt"
        case .lacivert: return "Lacivert"
        case .bordo: return "Bordo"
        case .kahve: return "Kahve"
        case .zeytin: return "Zeytin"
        }
    }

    var primary: Color {
        switch self {
        case .zumrut: return Color(light: 0x14604B, dark: 0x4FB393)
        case .lacivert: return Color(light: 0x1F3B6B, dark: 0x6F97D6)
        case .bordo: return Color(light: 0x7B2432, dark: 0xD0616F)
        case .kahve: return Color(light: 0x5D3F2E, dark: 0xBE8F70)
        case .zeytin: return Color(light: 0x4F5B2A, dark: 0xA6B45C)
        }
    }

    var palette: Palette { Palette(primary: primary) }
}

struct Palette {
    let primary: Color
    let accent = Color(light: 0xB58E2F, dark: 0xD8B75E)
    let background = Color(light: 0xF5F0E5, dark: 0x111512)
    let surface = Color(light: 0xFCFAF4, dark: 0x1A201D)
    let ink = Color(light: 0x1F2724, dark: 0xEEE8DA)
    let muted = Color(light: 0x6E7873, dark: 0x99A39D)
    let line = Color(light: 0xE2DACB, dark: 0x2A322E)
}

private struct PaletteKey: EnvironmentKey {
    static let defaultValue = AppTheme.zumrut.palette
}

extension EnvironmentValues {
    var palette: Palette {
        get { self[PaletteKey.self] }
        set { self[PaletteKey.self] = newValue }
    }
}

extension Color {
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light)
        })
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}

// MARK: - Yazı tipleri

extension Font {
    static func serif(_ style: Font.TextStyle, _ weight: Font.Weight = .semibold) -> Font {
        .system(style, design: .serif, weight: weight)
    }

    static func serifSize(_ size: CGFloat, _ weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }

    static func arabic(_ size: CGFloat) -> Font {
        .system(size: size, weight: .medium)
    }
}

// MARK: - Süsleme bileşenleri

/// Altın çizgi ortasında küçük bir elmas: başlıkların altında kullanılan ayraç.
struct OrnamentDivider: View {
    @Environment(\.palette) private var palette
    var width: CGFloat = 140

    var body: some View {
        HStack(spacing: 8) {
            line
            Image(systemName: "diamond.fill")
                .font(.system(size: 7))
            line
        }
        .foregroundStyle(palette.accent)
        .frame(width: width)
        .accessibilityHidden(true)
    }

    private var line: some View {
        Rectangle().frame(height: 1)
    }
}

/// Arka planda çok silik, sekiz köşeli yıldız döşemesi.
struct PatternBackground: View {
    @Environment(\.palette) private var palette

    var body: some View {
        Canvas { context, size in
            let cell: CGFloat = 92
            let radius = cell * 0.34
            var y: CGFloat = 0
            var row = 0
            while y < size.height + cell {
                var x: CGFloat = row.isMultiple(of: 2) ? 0 : cell / 2
                while x < size.width + cell {
                    let center = CGPoint(x: x, y: y)
                    var path = Path()
                    for k in 0..<8 {
                        let angle = Double(k) * .pi / 4
                        let outer = CGPoint(x: center.x + radius * cos(angle), y: center.y + radius * sin(angle))
                        let midAngle = angle + .pi / 8
                        let inner = CGPoint(x: center.x + radius * 0.6 * cos(midAngle), y: center.y + radius * 0.6 * sin(midAngle))
                        if k == 0 { path.move(to: outer) } else { path.addLine(to: outer) }
                        path.addLine(to: inner)
                    }
                    path.closeSubpath()
                    context.stroke(path, with: .color(palette.primary.opacity(0.045)), lineWidth: 1)
                    x += cell
                }
                y += cell * 0.87
                row += 1
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Sayacın etrafında dolan tesbih taneleri. 99'dan büyük hedeflerde taneler orantılı dolar.
struct BeadRing: View {
    @Environment(\.palette) private var palette
    var total: Int
    var filled: Int

    var body: some View {
        Canvas { context, size in
            let beads = min(max(total, 1), 99)
            let filledBeads: Int
            if total <= 99 {
                filledBeads = min(filled, beads)
            } else {
                filledBeads = Int((Double(filled) / Double(total) * Double(beads)).rounded(.down))
            }
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let radius = min(size.width, size.height) / 2 - 30
            let circumference = 2 * .pi * radius
            let diameter = min(15, circumference / CGFloat(beads) * 0.72)

            // Taneleri taşıyan ip
            context.stroke(
                Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)),
                with: .color(palette.primary.opacity(0.12)),
                lineWidth: 1
            )

            for i in 0..<beads {
                let angle = -Double.pi / 2 + Double(i) / Double(beads) * 2 * .pi
                let point = CGPoint(x: center.x + radius * cos(angle), y: center.y + radius * sin(angle))
                let rect = CGRect(x: point.x - diameter / 2, y: point.y - diameter / 2, width: diameter, height: diameter)
                let isFilled = i < filledBeads
                context.fill(Path(ellipseIn: rect), with: .color(isFilled ? palette.primary : palette.primary.opacity(0.16)))
            }

            // İmame: en tepedeki uzun tane
            let imameRect = CGRect(x: center.x - diameter * 0.45, y: center.y - radius - diameter * 1.9, width: diameter * 0.9, height: diameter * 1.6)
            context.fill(Path(roundedRect: imameRect, cornerRadius: diameter * 0.45), with: .color(palette.accent))
        }
        .accessibilityHidden(true)
    }
}

/// Küçük kapsül buton: alt kontrol satırındaki "Geri al" gibi işlemler için.
struct PillButtonStyle: ButtonStyle {
    @Environment(\.palette) private var palette
    @Environment(\.isEnabled) private var isEnabled
    var prominent = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.serif(.subheadline, .medium))
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .foregroundStyle(prominent ? palette.surface : palette.primary)
            .background(
                Capsule().fill(prominent ? palette.primary : palette.surface)
            )
            .overlay(
                Capsule().stroke(prominent ? Color.clear : palette.line, lineWidth: 1)
            )
            .opacity(configuration.isPressed ? 0.7 : (isEnabled ? 1 : 0.4))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// Kart görünümü: yüzey rengi, ince çerçeve.
struct CardModifier: ViewModifier {
    @Environment(\.palette) private var palette

    func body(content: Content) -> some View {
        content
            .background(palette.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(palette.line, lineWidth: 1)
            )
    }
}

extension View {
    func card() -> some View { modifier(CardModifier()) }
}

/// Geçmiş ekranındaki istatistik kutusu.
struct StatTile: View {
    @Environment(\.palette) private var palette
    let title: String
    let value: String
    var unit: String? = nil

    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.serif(.title, .semibold))
                .foregroundStyle(palette.ink)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            HStack(spacing: 3) {
                Text(title)
                if let unit {
                    Text(unit)
                }
            }
            .font(.caption)
            .foregroundStyle(palette.muted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .card()
    }
}

/// Sekmelerin tepesindeki ortak başlık: serif başlık, altında kısa açıklama, sağda isteğe bağlı eylem.
struct ScreenHeader<Trailing: View>: View {
    @Environment(\.palette) private var palette
    let title: String
    var subtitle: String? = nil
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.serif(.title2, .semibold))
                    .foregroundStyle(palette.ink)
                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(palette.muted)
                }
            }
            Spacer()
            trailing
        }
    }
}
