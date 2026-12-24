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

    /// Silinen elle kaydı, o gün başlamış olan hedeflerden geri çeker.
    static func withdraw(_ amount: Int, named name: String, on day: Int, in context: ModelContext) {
        let goals = (try? context.fetch(FetchDescriptor<LongGoal>(predicate: #Predicate { $0.name == name && $0.startKey <= day }))) ?? []
        for goal in goals { goal.done = max(0, goal.done - amount) }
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
        for custom in try context.fetch(FetchDescriptor<CustomDhikr>()) { context.delete(custom) }
        for goal in try context.fetch(FetchDescriptor<LongGoal>()) { context.delete(goal) }
    }

    static func resetCounters(_ defaults: UserDefaults) {
        counterKeys.forEach { defaults.removeObject(forKey: $0) }
    }
}

// MARK: - Hatırlatıcı bildirimi

enum Reminder {
    private static let identifier = "daily-reminder"

    /// Verilen saate günlük bildirim kurar. İzin alınamazsa false döner.
    @discardableResult
    static func schedule(minutesFromMidnight: Int) async -> Bool {
        let center = UNUserNotificationCenter.current()
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        guard granted else { return false }

        center.removePendingNotificationRequests(withIdentifiers: [identifier])

        let content = UNMutableNotificationContent()
        content.title = "Zikir vakti"
        content.body = "Bugünkü zikrini çekmeyi unutma."
        content.sound = .default

        var components = DateComponents()
        components.hour = minutesFromMidnight / 60
        components.minute = minutesFromMidnight % 60
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        try? await center.add(request)
        return true
    }

    /// Hatırlatıcı açıkken iOS'tan izin kapatıldıysa true.
    static func isBlocked() async -> Bool {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .denied
    }

    static func cancel() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [identifier])
    }
}
