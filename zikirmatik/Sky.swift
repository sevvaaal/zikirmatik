import SwiftUI

/// Günün gökyüzü için gereken an: gün içindeki dakika ve yılın günü.
struct SkyMoment: Equatable {
    var minutes: Int
    var dayOfYear: Int

    init(minutes: Int, dayOfYear: Int) {
        self.minutes = minutes
        self.dayOfYear = dayOfYear
    }

    init(_ date: Date = .now) {
        let calendar = Calendar(identifier: .gregorian)
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        minutes = (parts.hour ?? 12) * 60 + (parts.minute ?? 0)
        dayOfYear = calendar.ordinality(of: .day, in: .year, for: date) ?? 1
        #if DEBUG
        // Ekranı başka bir saatte görmek için: -skyMinutes 1170
        let override = UserDefaults.standard.integer(forKey: "skyMinutes")
        if override > 0 { minutes = override }
        #endif
    }

    /// Gün doğumu ve batımı. Konum istenmez; Türkiye'nin ortasına göre yaklaşık hesaplanır.
    var sun: (rise: Double, set: Double) {
        let latitude = 39.0 * .pi / 180
        let declination = -23.44 * .pi / 180 * cos(2 * .pi / 365 * Double(dayOfYear + 10))
        let halfDay = acos(-tan(latitude) * tan(declination)) / (2 * .pi) * 24 * 60
        let noon = 12.0 * 60 + 50
        return (noon - halfDay, noon + halfDay)
    }

    var isNight: Bool {
        Double(minutes) < sun.rise - 45 || Double(minutes) > sun.set + 60
    }
}

struct RGB: Equatable {
    var red: Double
    var green: Double
    var blue: Double

    init(_ hex: UInt32) {
        red = Double((hex >> 16) & 0xFF) / 255
        green = Double((hex >> 8) & 0xFF) / 255
        blue = Double(hex & 0xFF) / 255
    }

    func mixed(with other: RGB, _ amount: Double) -> RGB {
        var result = self
        result.red += (other.red - red) * amount
        result.green += (other.green - green) * amount
        result.blue += (other.blue - blue) * amount
        return result
    }

    var color: Color { Color(red: red, green: green, blue: blue) }
}

enum Sky {
    /// Yukarıdan aşağıya üç renk.
    private struct Tone {
        let light: [UInt32]
        let dark: [UInt32]
    }

    // Renkler, üzerlerindeki yazı her saatte okunacak kadar açık ya da koyu tutuldu;
    // SkyTests bunu denetler.
    private static let night = Tone(light: [0xC9D2E8, 0xDADDEC, 0xECE6E6], dark: [0x0A1024, 0x0F1730, 0x161C2E])
    private static let dawn = Tone(light: [0xCFCDE8, 0xEBD2DC, 0xF8DEC9], dark: [0x17163A, 0x332440, 0x462D38])
    private static let sunrise = Tone(light: [0xCFDDF2, 0xF3DDE6, 0xFFD9CC], dark: [0x1B2A4E, 0x3A2C52, 0x542C42])
    private static let morning = Tone(light: [0xD5E7F0, 0xEDF1EA, 0xF7F0DF], dark: [0x12283A, 0x172F38, 0x1C2E2C])
    private static let noon = Tone(light: [0xCBE3F0, 0xE3EFF0, 0xF5F0E5], dark: [0x10293D, 0x14303A, 0x18302E])
    private static let afternoon = Tone(light: [0xCFE3F2, 0xE9EDF2, 0xFBE9DF], dark: [0x14283F, 0x20304A, 0x352E48])
    private static let golden = Tone(light: [0xD3DFF2, 0xF6DDE0, 0xFFD2C0], dark: [0x1A2A4C, 0x3B2A4E, 0x562A3C])
    private static let sunset = Tone(light: [0xDBCAE0, 0xF6CAC0, 0xFBCB96], dark: [0x2A1A3C, 0x4E2438, 0x552C18])
    private static let dusk = Tone(light: [0xCECCE8, 0xE0CDE0, 0xF1D3CF], dark: [0x17153A, 0x2C1F45, 0x3F2540])

    static func colors(at moment: SkyMoment, dark: Bool) -> [RGB] {
        let sun = moment.sun
        let stops: [(at: Double, tone: Tone)] = [
            (0, night), (sun.rise - 80, night), (sun.rise - 35, dawn), (sun.rise + 10, sunrise),
            (sun.rise + 110, morning), ((sun.rise + sun.set) / 2, noon), (sun.set - 150, afternoon),
            (sun.set - 45, golden), (sun.set + 5, sunset), (sun.set + 40, dusk), (sun.set + 90, night), (1440, night),
        ]
        let now = min(max(Double(moment.minutes), 0), 1439)
        let next = stops.firstIndex { $0.at > now } ?? stops.count - 1
        let from = stops[next - 1], to = stops[next]
        let amount = (now - from.at) / (to.at - from.at)
        let start = dark ? from.tone.dark : from.tone.light
        let end = dark ? to.tone.dark : to.tone.light
        return zip(start, end).map {
            let color = RGB($0).mixed(with: RGB($1), amount)
            // Gündüz renkleri krem kâğıda yaklaştırılır; taneler öne çıksın, göz yorulmasın.
            return dark ? color : color.mixed(with: paper, 0.3)
        }
    }

    private static let paper = RGB(0xFBF7EE)

    /// Tesbihin arkasındaki ışığın rengi ve ortadaki gücü.
    static func glow(dark: Bool) -> (color: RGB, opacity: Double) {
        dark ? (RGB(0x9FB2E6), 0.13) : (paper, 0.85)
    }
}

private struct SkyMomentKey: EnvironmentKey {
    static let defaultValue: SkyMoment? = nil
}

extension EnvironmentValues {
    /// nil ise arka plan sade kâğıt rengidir.
    var skyMoment: SkyMoment? {
        get { self[SkyMomentKey.self] }
        set { self[SkyMomentKey.self] = newValue }
    }
}

/// Sekmelerin zemini: saate göre gökyüzü ya da sade renk.
struct SkyBackground: View {
    @Environment(\.palette) private var palette
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.skyMoment) private var moment
    /// Kaydırılan listelerde yıldızlar yazı ve kartların arkasından geçeceği için kapatılır.
    var showsStars = true

    var body: some View {
        ZStack {
            if let moment {
                LinearGradient(
                    colors: Sky.colors(at: moment, dark: colorScheme == .dark).map(\.color),
                    startPoint: .top,
                    endPoint: .bottom
                )
                if showsStars, moment.isNight, colorScheme == .dark {
                    NightStars()
                }
            } else {
                palette.background
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// Koyu görünümde geceleri üst tarafta duran birkaç küçük yıldız. Yazıların arkasına gelmeyecek yerlerdedir.
private struct NightStars: View {
    @Environment(\.palette) private var palette

    // Ekranın oranı olarak yer, pt olarak yarıçap
    private let stars: [(x: CGFloat, y: CGFloat, radius: CGFloat)] = [
        (0.09, 0.185, 4.5), (0.91, 0.205, 3.5), (0.16, 0.305, 3), (0.85, 0.325, 5),
        (0.05, 0.385, 2.5), (0.95, 0.42, 2.5),
    ]

    var body: some View {
        Canvas { context, size in
            for star in stars {
                let center = CGPoint(x: size.width * star.x, y: size.height * star.y)
                var path = Path()
                for k in 0..<16 {
                    let angle = Double(k) * .pi / 8 + 0.2
                    let radius = k.isMultiple(of: 2) ? star.radius : star.radius * 0.62
                    let point = CGPoint(x: center.x + radius * cos(angle), y: center.y + radius * sin(angle))
                    if k == 0 { path.move(to: point) } else { path.addLine(to: point) }
                }
                path.closeSubpath()
                context.fill(path, with: .color(palette.accent.opacity(0.7)))
            }
        }
        .allowsHitTesting(false)
    }
}
