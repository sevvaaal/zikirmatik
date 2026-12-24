import Foundation
import SwiftData

/// Tamamlanan her tur için bir kayıt.
@Model
final class DhikrRecord {
    var name: String
    var arabic: String = ""
    var count: Int
    var date: Date

    init(name: String, arabic: String = "", count: Int, date: Date = .now) {
        self.name = name
        self.arabic = arabic
        self.count = count
        self.date = date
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
    var day: Date
    var count: Int

    init(day: Date, count: Int = 0) {
        self.day = day
        self.count = count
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
