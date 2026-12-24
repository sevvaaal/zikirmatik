import SwiftUI
import Testing
@testable import zikirmatik

@MainActor
@Suite("Gökyüzü")
struct SkyTests {
    private func luminance(_ color: RGB) -> Double {
        func linear(_ v: Double) -> Double { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(color.red) + 0.7152 * linear(color.green) + 0.0722 * linear(color.blue)
    }

    private func luminance(_ color: Color, _ style: UIUserInterfaceStyle) -> Double {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0
        UIColor(color).resolvedColor(with: UITraitCollection(userInterfaceStyle: style)).getRed(&r, green: &g, blue: &b, alpha: nil)
        var rgb = RGB(0)
        (rgb.red, rgb.green, rgb.blue) = (r, g, b)
        return luminance(rgb)
    }

    private func contrast(_ a: Double, _ b: Double) -> Double { (max(a, b) + 0.05) / (min(a, b) + 0.05) }

    @Test("Yazılar yılın her döneminde, her saatte ve her temada okunur", arguments: [1, 80, 172, 265, 355])
    func textIsReadable(day: Int) {
        for style in [UIUserInterfaceStyle.light, .dark] {
            // levels: ışığın tam ortası dahil. titleLevels: başlıklar üst yarıda, ışık orada sönmüştür.
            var levels: [Double] = [], titleLevels: [Double] = []
            for minutes in stride(from: 0, to: 1440, by: 10) {
                let colors = Sky.colors(at: SkyMoment(minutes: minutes, dayOfYear: day), dark: style == .dark)
                // Sayı ve hedef, tesbihin arkasındaki ışığın üstünde durur.
                let glow = Sky.glow(dark: style == .dark)
                levels += (colors + colors.map { $0.mixed(with: glow.color, glow.opacity) }).map(luminance)
                titleLevels += (colors + colors.prefix(2).map { $0.mixed(with: glow.color, glow.opacity * 0.3) }).map(luminance)
            }
            let worst = style == .dark ? levels.max()! : levels.min()!
            let worstTitle = style == .dark ? titleLevels.max()! : titleLevels.min()!
            let palette = AppTheme.zumrut.palette.onSky
            #expect(contrast(luminance(palette.ink, style), worst) >= 7)
            #expect(contrast(luminance(palette.muted, style), worst) >= 4.5)
            // Ana renk yalnız büyük başlıklarda doğrudan gökyüzünün üstünde.
            for theme in AppTheme.allCases {
                #expect(contrast(luminance(theme.primary, style), worstTitle) >= 3, "\(theme.label)")
                // Kart ve düğmelerin üstündeki küçük yazılar.
                #expect(contrast(luminance(theme.primary, style), luminance(palette.surface, style)) >= 4, "\(theme.label)")
            }
        }
    }

    @Test("Gün doğumu ve batımı mevsime göre kayar")
    func seasons() {
        let summer = SkyMoment(minutes: 0, dayOfYear: 172).sun, winter = SkyMoment(minutes: 0, dayOfYear: 355).sun
        #expect(summer.rise < winter.rise)
        #expect(summer.set > winter.set)
        #expect((14.5...15.2).contains((summer.set - summer.rise) / 60))
        #expect((9.0...9.7).contains((winter.set - winter.rise) / 60))
    }

    @Test("Renkler gün boyunca sıçramadan değişir")
    func isSmooth() {
        for dark in [false, true] {
            for minute in 0..<1440 {
                let now = Sky.colors(at: SkyMoment(minutes: minute, dayOfYear: 172), dark: dark)
                let next = Sky.colors(at: SkyMoment(minutes: (minute + 1) % 1440, dayOfYear: 172), dark: dark)
                for (a, b) in zip(now, next) {
                    #expect(abs(a.red - b.red) + abs(a.green - b.green) + abs(a.blue - b.blue) < 0.03)
                }
            }
        }
    }
}
