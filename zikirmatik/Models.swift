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

    init(name: String, arabic: String = "", count: Int, date: Date = .now, isManual: Bool = false) {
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

    init(dhikrKey: String, name: String, amount: Int, done: Int = 0, startKey: Int, endKey: Int) {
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
    func dailyNeed(today: Int) -> Int? {
        let days = daysLeft(today: today)
        guard days > 0 else { return nil }
        return (remaining + days - 1) / days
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
