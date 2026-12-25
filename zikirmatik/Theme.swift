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
        case .bordo: return Color(light: 0x7B2432, dark: 0xDB7480)
        case .kahve: return Color(light: 0x5D3F2E, dark: 0xBE8F70)
        case .zeytin: return Color(light: 0x4F5B2A, dark: 0xA6B45C)
        }
    }

    var palette: Palette { Palette(primary: primary, beads: rawValue) }
}

struct Palette {
    let primary: Color
    /// Çizilen tanelerin adı. Koyu görünümde aynı adla, alt tonu temaya uyan ay taşı gelir.
    let beads: String
    let accent = Color(light: 0xB58E2F, dark: 0xD8B75E)
    var background = Color(light: 0xF5F0E5, dark: 0x111512)
    var surface = Color(light: 0xFCFAF4, dark: 0x1A201D)
    let ink = Color(light: 0x1F2724, dark: 0xEEE8DA)
    var muted = Color(light: 0x5F6964, dark: 0x99A39D)
    var line = Color(light: 0xE2DACB, dark: 0x2A322E)

    /// Grafik ve ilerleme çubukları: suyla açılmış boya gibi yumuşak geçiş.
    var wash: LinearGradient {
        LinearGradient(colors: [primary, primary.opacity(0.68)], startPoint: .top, endPoint: .bottom)
    }

    /// Gökyüzü zemininde ikincil yazı ve çizgiler biraz daha belirgin olmalı;
    /// gece kartlar ve açılan sayfalar yeşilimsi siyah yerine laciverte döner.
    var onSky: Palette {
        var copy = self
        copy.muted = Color(light: 0x464F4B, dark: 0xB4BDB7)
        copy.line = ink.opacity(0.18)
        copy.background = Color(light: 0xF5F0E5, dark: 0x0F1424)
        copy.surface = Color(light: 0xFCFAF4, dark: 0x1B2238)
        return copy
    }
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

/// Başlıkların altındaki ayraç: ortada küçük bir elmas, iki yanında uçları incelen fırça darbesi.
struct OrnamentDivider: View {
    @Environment(\.palette) private var palette
    var width: CGFloat = 140

    var body: some View {
        HStack(spacing: 7) {
            BrushStroke()
            Image(systemName: "diamond.fill")
                .font(.system(size: 7))
            BrushStroke()
                .rotationEffect(.degrees(180))
        }
        .foregroundStyle(palette.accent)
        .frame(width: width)
        .accessibilityHidden(true)
    }
}

/// Soldan ince başlayıp sağa doğru dolgunlaşan, hafif kavisli fırça izi.
private struct BrushStroke: View {
    var body: some View {
        Shape().frame(height: 5)
    }

    private struct Shape: SwiftUI.Shape {
        func path(in rect: CGRect) -> Path {
            func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                CGPoint(x: rect.minX + rect.width * x, y: rect.minY + rect.height * y)
            }
            var path = Path()
            path.move(to: point(0, 0.62))
            path.addCurve(to: point(0.97, 0.24), control1: point(0.35, 0.30), control2: point(0.65, 0.42))
            path.addQuadCurve(to: point(0.95, 0.76), control: point(1.03, 0.52))
            path.addCurve(to: point(0, 0.62), control1: point(0.65, 0.78), control2: point(0.35, 0.50))
            path.closeSubpath()
            return path
        }
    }
}

/// Tesbihin arkasındaki yumuşak ışık. Gündüz krem, gece ay ışığı gibi soluk mavi.
struct BeadGlow: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let glow = Sky.glow(dark: colorScheme == .dark)
        GeometryReader { geo in
            // Kenarı belli olmasın diye çan eğrisi gibi söner.
            let stops = (0...12).map { step in
                let t = Double(step) / 12
                let fade = (exp(-4.5 * t * t) - exp(-4.5)) / (1 - exp(-4.5))
                return Gradient.Stop(color: glow.color.color.opacity(glow.opacity * fade), location: t)
            }
            let radius = min(geo.size.width, geo.size.height) * 1.05
            RadialGradient(stops: stops, center: .center, startRadius: 0, endRadius: radius)
                .frame(width: radius * 2, height: radius * 2)
                .position(x: geo.size.width / 2, y: geo.size.height / 2)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Sayacın etrafında dolan tesbih. Sayım alttaki püskülün solundan başlar, saat yönünde ilerler.
/// 99'dan büyük hedeflerde taneler orantılı dolar.
struct BeadRing: View {
    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var total: Int
    var filled: Int

    /// Tur her dolduğunda artar, püskülü sallar.
    @State private var completions = 0

    private static let margin: CGFloat = 36
    private static let minimumRadius: CGFloat = 52
    static let outerPadding: CGFloat = 22

    /// Ortadaki sayının yan boşluğu: halka çiziliyorsa içine sığar, çizilmiyorsa bütün alanı kullanır.
    static func numberInset(side: CGFloat) -> CGFloat {
        let radius = side / 2 - outerPadding - margin
        return radius >= minimumRadius ? outerPadding + margin + 8 : 4
    }
    private static let kinds = 4

    var body: some View {
        GeometryReader { geo in
            let radius = max(min(geo.size.width, geo.size.height) / 2 - Self.margin, 0)
            // Küçük ekranda büyük yazı yer bırakmazsa halka sayının üstüne binmesin, yalnız sayı kalsın.
            if radius >= Self.minimumRadius {
                beads(radius: radius)
                tassel
                    .position(x: geo.size.width / 2, y: geo.size.height / 2 + radius + 22)
            }
        }
        .background { BeadGlow() }
        .onChange(of: filled) { old, new in
            if new >= total, old < total, !reduceMotion { completions += 1 }
        }
        .accessibilityHidden(true)
    }

    private func beads(radius: CGFloat) -> some View {
        Canvas { context, size in
            let beads = min(max(total, 1), 99)
            let filledBeads: Int
            if total <= 99 {
                filledBeads = min(filled, beads)
            } else {
                filledBeads = Int((Double(filled) / Double(total) * Double(beads)).rounded(.down))
            }
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            // Püskülün iki yanında birer tanelik boşluk kalır.
            let step = 2 * Double.pi / (Double(beads) + 0.8)
            let diameter = min(30, radius * 0.23, radius * step * 0.94)
            let images = (0..<Self.kinds).map { context.resolve(Image("tane-\(palette.beads)-\($0)")) }

            func angle(_ index: Double) -> Double { .pi / 2 + (index + 0.9) * step }

            // İp yalnızca tanelerin arasında görünür; soluk tanelerin içinden geçmez.
            let halfBead = Double(diameter / 2 / max(radius, 1))
            for i in -1..<beads {
                let from = i < 0 ? Double.pi / 2 : angle(Double(i)) + halfBead
                let to = i == beads - 1 ? 2.5 * .pi : angle(Double(i + 1)) - halfBead
                guard to > from else { continue }
                var thread = Path()
                thread.addArc(center: center, radius: radius, startAngle: .radians(from), endAngle: .radians(to), clockwise: false)
                context.stroke(thread, with: .color(palette.accent.opacity(0.7)), lineWidth: 1)
            }

            for i in 0..<beads {
                // Taneler el yapımı gibi: biçim ve boy sırayla, her çizimde aynı kalacak şekilde değişir.
                let kind = (i * 7 + i / 3) % Self.kinds
                let side = diameter * (1 + 0.05 * sin(Double(i) * 2.4)) * Self.imageScale
                let a = angle(Double(i))
                let rect = CGRect(
                    x: center.x + radius * cos(a) - side / 2,
                    y: center.y + radius * sin(a) - side / 2,
                    width: side,
                    height: side
                )
                context.opacity = i < filledBeads ? 1 : 0.26
                context.draw(images[kind], in: rect)
            }
        }
    }

    /// Tane resimlerinin çevresinde pay var; tane, karenin bu kadarda birini kaplar.
    private static let imageScale: CGFloat = 160 / 122

    private var tassel: some View {
        Image("puskul")
            .resizable()
            .scaledToFit()
            .frame(height: 54)
            .keyframeAnimator(initialValue: 0.0, trigger: completions) { image, degrees in
                image.rotationEffect(.degrees(degrees), anchor: .top)
            } keyframes: { _ in
                CubicKeyframe(13, duration: 0.22)
                CubicKeyframe(-10, duration: 0.34)
                CubicKeyframe(6, duration: 0.32)
                CubicKeyframe(-3, duration: 0.3)
                CubicKeyframe(0, duration: 0.28)
            }
    }
}

/// Uzun vadeli hedeflerin ilerleme çubuğu.
struct WashBar: View {
    @Environment(\.palette) private var palette
    /// 0 ile 1 arası
    var value: Double

    var body: some View {
        GeometryReader { geo in
            Capsule().fill(palette.line)
            if value > 0 {
                Capsule()
                    .fill(LinearGradient(colors: [palette.primary.opacity(0.68), palette.primary], startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(geo.size.width * min(value, 1), 8))
            }
        }
        .frame(height: 8)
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
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .frame(minWidth: 44, minHeight: 44)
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

/// Çok büyük yazıda kesilmesin diye yalnız simgeye inen düğme etiketi.
struct AdaptiveLabel: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let title: String
    let systemImage: String
    var isIconTrailing = false

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            Image(systemName: systemImage)
        } else if isIconTrailing {
            HStack(spacing: 6) {
                Text(title)
                Image(systemName: systemImage)
            }
        } else {
            Label(title, systemImage: systemImage)
        }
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
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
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
