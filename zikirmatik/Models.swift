import Foundation
import SwiftData

/// Tamamlanan her tur için bir kayıt.
@Model
final class DhikrRecord {
    var name: String
    var arabic: String = ""
    var count: Int
    var date: Date
    /// Sayaçla değil, elle eklenen kayıt.
    var isManual: Bool = false
    /// Hangi zikre ait olduğu; ad sonradan değişse de aynı kalır. Boş = eski kayıt.
    var dhikrKey: String = ""
    /// Yazıldığı gün; gün başlangıcı ya da saat dilimi sonradan değişse de aynı kalır. 0 = eski kayıt.
    var dayKey: Int = 0

    /// Eski kayıtların günü tarihinden hesaplanır.
    var day: Int { dayKey == 0 ? AppDay.key(for: date) : dayKey }

    init(name: String, arabic: String = "", count: Int, date: Date = .now, isManual: Bool = false, dhikrKey: String = "", dayKey: Int? = nil) {
        self.dhikrKey = dhikrKey
        self.dayKey = dayKey ?? AppDay.key(for: date)
        self.name = name
        self.arabic = arabic
        self.count = count
        self.date = date
        self.isManual = isManual
    }
}

/// Kullanıcının kendi eklediği zikirler.
@Model
final class CustomDhikr {
    var id: UUID
    var name: String
    var arabic: String
    var meaning: String
    var target: Int
    var createdAt: Date

    init(name: String, arabic: String = "", meaning: String = "", target: Int = 33) {
        self.id = UUID()
        self.name = name
        self.arabic = arabic
        self.meaning = meaning
        self.target = target
        self.createdAt = .now
    }
}

/// Gün başına toplam çekilen zikir; günlük hedef, seri ve grafik buradan beslenir.
@Model
final class DailyStat {
    /// Eski sürümden kalan kayıtlar için; gün artık `dayKey` ile tanınır.
    var day: Date
    /// 20261224 biçiminde gün; saat dilimi değişse de aynı kalır. 0 = eski kayıt, çevrilecek.
    var dayKey: Int = 0
    var count: Int

    init(dayKey: Int, count: Int = 0) {
        self.day = AppDay.date(dayKey)
        self.dayKey = dayKey
        self.count = count
    }
}

/// Bir zikrin bir gündeki toplamı. Günün asıl toplamı `DailyStat`'ta; bu onun dökümü.
@Model
final class DhikrDay {
    var dayKey: Int = 0
    /// "preset:…", "custom:…", "esma:<sıra>" ya da "tesbihat:<adım>"
    var dhikrKey: String = ""
    var count: Int = 0

    init(dayKey: Int, dhikrKey: String, count: Int = 0) {
        self.dayKey = dayKey
        self.dhikrKey = dhikrKey
        self.count = count
    }
}

/// "40 günde 10.000 salavat" gibi uzun vadeli hedef.
@Model
final class LongGoal {
    var dhikrKey: String
    /// Zikir silinse de hedefin adı kalsın.
    var name: String
    var amount: Int
    var done: Int
    var startKey: Int
    /// Son gün, dahil.
    var endKey: Int
    /// Hedef konmadan önce eklenen kayıtlar silinince ilerleme düşmesin diye.
    var createdAt: Date = Date.distantPast

    init(dhikrKey: String, name: String, amount: Int, done: Int = 0, startKey: Int, endKey: Int, createdAt: Date = .now) {
        self.createdAt = createdAt
        self.dhikrKey = dhikrKey
        self.name = name
        self.amount = amount
        self.done = done
        self.startKey = startKey
        self.endKey = endKey
    }

    var remaining: Int { max(amount - done, 0) }

    /// Bugün dahil kalan gün; süre geçtiyse 0.
    func daysLeft(today: Int) -> Int { max(AppDay.days(from: today, to: endKey) + 1, 0) }

    /// Yetişmek için günde kaç tane gerektiği; süre geçtiyse nil.
    /// Bugün çekilenler hesaba katılır, sayı gün içinde azalıp ertesi gün geri çıkmaz.
    func dailyNeed(today: Int, countedToday: Int = 0) -> Int? {
        let days = daysLeft(today: today)
        guard days > 0 else { return nil }
        return (remaining + min(countedToday, done) + days - 1) / days
    }
}

/// Bir zikrin kaldığı yer; başka zikre geçilip dönülünce buradan devam edilir.
struct DhikrProgress: Codable, Equatable {
    static let storageKey = "dhikrProgress"

    var count: Int
    var rounds: Int
    /// 0 = sınırsız
    var target: Int

    static func decode(_ data: Data) -> [String: DhikrProgress] {
        (try? JSONDecoder().decode([String: DhikrProgress].self, from: data)) ?? [:]
    }

    static func encode(_ all: [String: DhikrProgress]) -> Data {
        (try? JSONEncoder().encode(all)) ?? Data()
    }
}
