import Foundation
import SwiftData
import UIKit
import AudioToolbox
import UserNotifications

/// Uygulama tümüyle Türkçe; tarih ve gün adları da cihaz dilinden bağımsız Türkçe gösterilir.
let appLocale = Locale(identifier: "tr_TR")

enum SettingsKey {
    static let theme = "themeColor"
    static let haptics = "hapticsEnabled"
    static let completionSound = "completionSoundEnabled"
    static let tapSound = "tapSoundEnabled"
    static let keepAwake = "keepScreenAwake"
    static let dailyGoal = "dailyGoal"
    static let reminderEnabled = "reminderEnabled"
    static let reminderMinutes = "reminderMinutes"
    static let dayStartHour = "dayStartHour"
    static let skyBackground = "skyBackground"

    static let all = [
        theme, haptics, completionSound, tapSound, keepAwake, dailyGoal,
        reminderEnabled, reminderMinutes, dayStartHour, skyBackground, "isCountdown",
    ]

    static let defaults: [String: Any] = [
        haptics: true,
        completionSound: true,
        tapSound: false,
        keepAwake: true,
        dailyGoal: 100,
        reminderEnabled: false,
        reminderMinutes: 21 * 60,
        dayStartHour: 0,
        skyBackground: true,
    ]
}

// MARK: - Titreşim ve ses

enum Feedback {
    private static let light = UIImpactFeedbackGenerator(style: .light)
    private static let heavy = UIImpactFeedbackGenerator(style: .heavy)
    private static let defaults = UserDefaults.standard
    /// Cami modunda ses hiç çıkmaz.
    static var isQuiet = false

    static func prepare() {
        light.prepare()
        heavy.prepare()
    }

    static func tap() {
        if defaults.bool(forKey: SettingsKey.haptics) { light.impactOccurred() }
        if !isQuiet && defaults.bool(forKey: SettingsKey.tapSound) { AudioServicesPlaySystemSound(1104) }
    }

    static func complete() {
        if defaults.bool(forKey: SettingsKey.haptics) {
            heavy.impactOccurred()
            if isQuiet {
                // Ekrana bakmadan da turun bittiği anlaşılsın: üç güçlü titreşim.
                for pulse in 1...2 {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.18 * Double(pulse)) { heavy.impactOccurred() }
                }
            }
        }
        if !isQuiet && defaults.bool(forKey: SettingsKey.completionSound) { AudioServicesPlaySystemSound(1057) }
    }
}

// MARK: - Günlük istatistik

enum DailyStats {
    static func stat(for key: Int, in context: ModelContext) -> DailyStat {
        var descriptor = FetchDescriptor<DailyStat>(predicate: #Predicate { $0.dayKey == key })
        descriptor.fetchLimit = 1
        if let existing = try? context.fetch(descriptor).first {
            return existing
        }
        let stat = DailyStat(dayKey: key)
        context.insert(stat)
        return stat
    }

    static func add(_ delta: Int, on key: Int = AppDay.key(), in context: ModelContext) {
        let stat = stat(for: key, in: context)
        stat.count = max(0, stat.count + delta)
    }

    /// Günün toplamına ve o zikrin günlük dökümüne birlikte yazar.
    static func add(_ delta: Int, for dhikrKey: String, on key: Int = AppDay.key(), in context: ModelContext) {
        add(delta, on: key, in: context)
        var descriptor = FetchDescriptor<DhikrDay>(predicate: #Predicate { $0.dayKey == key && $0.dhikrKey == dhikrKey })
        descriptor.fetchLimit = 1
        if let existing = try? context.fetch(descriptor).first {
            existing.count = max(0, existing.count + delta)
        } else if delta > 0 {
            context.insert(DhikrDay(dayKey: key, dhikrKey: dhikrKey, count: delta))
        }
    }

    /// Son dokunuşu, o zikrin dokunarak en son çekildiği günden düşer. Dün yarım kalan sayım
    /// bugün geri alınırsa bugün çekilen başka zikirler ve elle eklenenler eksilmez.
    static func undo(for dhikrKey: String, in context: ModelContext) {
        let days = (try? context.fetch(FetchDescriptor<DhikrDay>(
            predicate: #Predicate { $0.dhikrKey == dhikrKey && $0.count > 0 },
            sortBy: [SortDescriptor(\.dayKey, order: .reverse)]
        ))) ?? []
        let manual = (try? context.fetch(FetchDescriptor<DhikrRecord>(
            predicate: #Predicate { $0.dhikrKey == dhikrKey && $0.isManual }
        ))) ?? []
        let day = days.first { day in
            day.count > manual.filter { $0.day == day.dayKey }.reduce(0) { $0 + $1.count }
        }?.dayKey ?? AppDay.key()
        add(-1, for: dhikrKey, on: day, in: context)
    }

    static func count(on key: Int, in stats: [DailyStat]) -> Int {
        stats.first { $0.dayKey == key }?.count ?? 0
    }

    /// Bugünden (ya da bugün henüz sıfırsa dünden) geriye doğru kesintisiz zikir çekilen gün sayısı.
    static func streak(_ stats: [DailyStat], today: Int) -> Int {
        let active = Set(stats.filter { $0.count > 0 }.map(\.dayKey))
        var day = active.contains(today) ? today : AppDay.shift(today, by: -1)
        var streak = 0
        while active.contains(day) {
            streak += 1
            day = AppDay.shift(day, by: -1)
        }
        return streak
    }

    /// Eski kayıtlara gün numarası verir, aynı güne düşenleri birleştirir.
    static func migrate(in context: ModelContext) {
        let legacy = (try? context.fetch(FetchDescriptor<DailyStat>(predicate: #Predicate { $0.dayKey == 0 }))) ?? []
        guard !legacy.isEmpty else { return }
        for stat in legacy {
            // Gece yarısı yerine öğleye bakılırsa, aradaki saat dilimi farkı günü kaydırmaz.
            stat.dayKey = AppDay.key(for: stat.day.addingTimeInterval(12 * 3600), startHour: 0)
        }
        let all = (try? context.fetch(FetchDescriptor<DailyStat>())) ?? []
        for (_, sameDay) in Dictionary(grouping: all, by: \.dayKey) where sameDay.count > 1 {
            sameDay[0].count = sameDay.reduce(0) { $0 + $1.count }
            sameDay.dropFirst().forEach { context.delete($0) }
        }
        try? context.save()
    }
}

// MARK: - Uzun vadeli hedefler

enum LongGoals {
    /// Zikir sekmesinde çekilenleri, o zikre konmuş hedeflere ekler.
    static func add(_ delta: Int, for dhikrKey: String, in context: ModelContext) {
        let goals = (try? context.fetch(FetchDescriptor<LongGoal>(predicate: #Predicate { $0.dhikrKey == dhikrKey }))) ?? []
        for goal in goals { goal.done = max(0, goal.done + delta) }
    }

    /// Silinen elle kaydı, kayıttan önce konmuş hedeflerden geri çeker.
    static func withdraw(_ record: DhikrRecord, in context: ModelContext) {
        let goals = (try? context.fetch(FetchDescriptor<LongGoal>())) ?? []
        for goal in goals where goal.startKey <= record.day && goal.createdAt <= record.date {
            // Eski kayıtlarda anahtar yok, ada bakılır.
            let matches = record.dhikrKey.isEmpty ? goal.name == record.name : goal.dhikrKey == record.dhikrKey
            if matches { goal.done = max(0, goal.done - record.count) }
        }
    }

    /// Sayaç ekranında gösterilecek hedef: bitmemiş, süresi geçmemiş, sonu en yakın olan.
    static func current(for dhikrKey: String, in goals: [LongGoal], today: Int) -> LongGoal? {
        goals.filter { $0.dhikrKey == dhikrKey && $0.remaining > 0 && $0.daysLeft(today: today) > 0 }
            .min { $0.endKey < $1.endKey }
    }
}

// MARK: - Verileri silme

enum AppData {
    /// Üç sayacın UserDefaults'ta duran durumu.
    static let counterKeys = [
        "count", "completedRounds", "target", "selectedDhikrKey", DhikrProgress.storageKey,
        "esmaIndex", "esmaCount", EsmaSession.storageKey,
        "tesbihatStep", "tesbihatCount", "tesbihatCompleted", TesbihatSession.storageKey, "tesbihatLastTap",
    ]

    /// Kayıtları, eklenen zikirleri, hedefleri ve sayaçları siler; ayarlara dokunmaz.
    static func clear(in context: ModelContext, defaults: UserDefaults = .standard) throws {
        try deleteModels(in: context)
        try context.save()
        resetCounters(defaults)
    }

    static func deleteModels(in context: ModelContext) throws {
        for record in try context.fetch(FetchDescriptor<DhikrRecord>()) { context.delete(record) }
        for stat in try context.fetch(FetchDescriptor<DailyStat>()) { context.delete(stat) }
        for day in try context.fetch(FetchDescriptor<DhikrDay>()) { context.delete(day) }
        for custom in try context.fetch(FetchDescriptor<CustomDhikr>()) { context.delete(custom) }
        for goal in try context.fetch(FetchDescriptor<LongGoal>()) { context.delete(goal) }
    }

    static func resetCounters(_ defaults: UserDefaults) {
        counterKeys.forEach { defaults.removeObject(forKey: $0) }
    }
}

// MARK: - Hatırlatıcı bildirimi

enum Reminder {
    /// Haftanın her günü için ayrı bildirim; böylece hedefi dolan gün tek başına atlanabilir.
    private static let identifiers = (1...7).map { "daily-reminder-\($0)" }
    /// Atlanan günün sonraki haftaları; uygulama bir süre açılmazsa o gün susmasın.
    private static let laterIdentifiers = (2...4).map { "daily-reminder-week-\($0)" }
    /// Tek tekrarlı bildirim kullanan önceki sürümden kalan.
    private static let legacyIdentifier = "daily-reminder"

    static func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    /// Bekleyen bildirimleri ayarlara uydurur. İzin istemez.
    static func sync(isEnabled: Bool, minutes: Int, isGoalMet: Bool) async {
        let center = UNUserNotificationCenter.current()
        guard isEnabled else {
            center.removePendingNotificationRequests(withIdentifiers: identifiers + laterIdentifiers + [legacyIdentifier])
            return
        }
        guard await !isBlocked() else { return }
        center.removePendingNotificationRequests(withIdentifiers: laterIdentifiers + [legacyIdentifier])
        for request in requests(minutes: minutes, isGoalMet: isGoalMet) {
            // Ayar bu arada değiştiyse yeni görev kendi bildirimlerini kurar.
            guard !Task.isCancelled else { return }
            try? await center.add(request)
        }
    }

    /// Haftanın yedi günü. Bugünün hedefi dolduysa o günün bildirimi bugün atlanır,
    /// sonraki dört hafta için tek tek kurulur; uygulama her açıldığında liste yenilenir.
    static func requests(minutes: Int, isGoalMet: Bool, now: Date = .now, startHour: Int = AppDay.startHour) -> [UNNotificationRequest] {
        let calendar = Calendar(identifier: .gregorian)
        let time = DateComponents(hour: minutes / 60, minute: minutes % 60)
        let next = calendar.nextDate(after: now, matching: time, matchingPolicy: .nextTime) ?? now
        let isNextToday = AppDay.key(for: next, startHour: startHour) == AppDay.key(for: now, startHour: startHour)
        let skipped = isGoalMet && isNextToday ? calendar.component(.weekday, from: next) : nil

        let content = UNMutableNotificationContent()
        content.title = "Zikir vakti"
        content.body = "Bugünkü zikrini çekmeyi unutma."
        content.sound = .default

        func request(_ identifier: String, _ components: DateComponents, repeats: Bool) -> UNNotificationRequest {
            // Telefon başka bir takvim kullansa da gün ve yıl miladi okunsun.
            var components = components
            components.calendar = calendar
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: repeats)
            return UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        }

        return (1...7).flatMap { weekday -> [UNNotificationRequest] in
            guard weekday == skipped else {
                var components = time
                components.weekday = weekday
                return [request(identifiers[weekday - 1], components, repeats: true)]
            }
            return zip(1...4, [identifiers[weekday - 1]] + laterIdentifiers).compactMap { week, identifier in
                guard let later = calendar.date(byAdding: .day, value: 7 * week, to: next) else { return nil }
                return request(identifier, calendar.dateComponents([.year, .month, .day, .hour, .minute], from: later), repeats: false)
            }
        }
    }

    /// iOS izni yoksa true: reddedilmiş ya da yeni telefonda henüz sorulmamış.
    static func isBlocked() async -> Bool {
        let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        return status == .denied || status == .notDetermined
    }
}
