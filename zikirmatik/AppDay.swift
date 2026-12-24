import Foundation

/// Günü saat diliminden bağımsız bir sayıyla (20261224) tanır.
/// Kullanıcı isterse gün gece yarısı yerine daha geç bir saatte başlar.
enum AppDay {
    static var startHour: Int { UserDefaults.standard.integer(forKey: SettingsKey.dayStartHour) }

    /// Cihaz başka takvim kullansa da günler miladi takvimle tutulur.
    private static func calendar(_ timeZone: TimeZone = .current) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }

    static func key(for date: Date = .now, startHour: Int = AppDay.startHour, timeZone: TimeZone = .current) -> Int {
        let calendar = calendar(timeZone)
        var day = date
        if calendar.component(.hour, from: date) < startHour {
            day = calendar.date(byAdding: .day, value: -1, to: date) ?? date
        }
        let parts = calendar.dateComponents([.year, .month, .day], from: day)
        return parts.year! * 10_000 + parts.month! * 100 + parts.day!
    }

    /// Günün öğle vakti; gösterim ve gün hesabı için.
    static func date(_ key: Int) -> Date {
        let parts = DateComponents(year: key / 10_000, month: key / 100 % 100, day: key % 100, hour: 12)
        return calendar().date(from: parts) ?? .now
    }

    static func shift(_ key: Int, by days: Int) -> Int {
        let shifted = calendar().date(byAdding: .day, value: days, to: date(key)) ?? date(key)
        return self.key(for: shifted, startHour: 0)
    }

    static func days(from start: Int, to end: Int) -> Int {
        calendar().dateComponents([.day], from: date(start), to: date(end)).day ?? 0
    }
}
