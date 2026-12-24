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

    static let defaults: [String: Any] = [
        haptics: true,
        completionSound: true,
        tapSound: false,
        keepAwake: true,
        dailyGoal: 100,
        reminderEnabled: false,
        reminderMinutes: 21 * 60,
    ]
}

// MARK: - Titreşim ve ses

enum Feedback {
    private static let light = UIImpactFeedbackGenerator(style: .light)
    private static let heavy = UIImpactFeedbackGenerator(style: .heavy)
    private static let defaults = UserDefaults.standard

    static func prepare() {
        light.prepare()
        heavy.prepare()
    }

    static func tap() {
        if defaults.bool(forKey: SettingsKey.haptics) { light.impactOccurred() }
        if defaults.bool(forKey: SettingsKey.tapSound) { AudioServicesPlaySystemSound(1104) }
    }

    static func complete() {
        if defaults.bool(forKey: SettingsKey.haptics) { heavy.impactOccurred() }
        if defaults.bool(forKey: SettingsKey.completionSound) { AudioServicesPlaySystemSound(1057) }
    }
}

// MARK: - Günlük istatistik

enum DailyStats {
    static func today(in context: ModelContext) -> DailyStat {
        let day = Calendar.current.startOfDay(for: .now)
        var descriptor = FetchDescriptor<DailyStat>(predicate: #Predicate { $0.day == day })
        descriptor.fetchLimit = 1
        if let existing = try? context.fetch(descriptor).first {
            return existing
        }
        let stat = DailyStat(day: day)
        context.insert(stat)
        return stat
    }

    static func add(_ delta: Int, in context: ModelContext) {
        let stat = today(in: context)
        stat.count = max(0, stat.count + delta)
    }

    /// Bugünden (ya da bugün henüz sıfırsa dünden) geriye doğru kesintisiz zikir çekilen gün sayısı.
    static func streak(_ stats: [DailyStat]) -> Int {
        let calendar = Calendar.current
        let active = Set(stats.filter { $0.count > 0 }.map { calendar.startOfDay(for: $0.day) })
        var day = calendar.startOfDay(for: .now)
        if !active.contains(day) {
            day = calendar.date(byAdding: .day, value: -1, to: day)!
        }
        var streak = 0
        while active.contains(day) {
            streak += 1
            day = calendar.date(byAdding: .day, value: -1, to: day)!
        }
        return streak
    }
}

// MARK: - Verileri silme

enum AppData {
    /// Kayıtları, eklenen zikirleri ve sayaçları siler; ayarlara dokunmaz.
    static func clear(in context: ModelContext, defaults: UserDefaults = .standard) throws {
        for record in try context.fetch(FetchDescriptor<DhikrRecord>()) { context.delete(record) }
        for stat in try context.fetch(FetchDescriptor<DailyStat>()) { context.delete(stat) }
        for custom in try context.fetch(FetchDescriptor<CustomDhikr>()) { context.delete(custom) }
        try context.save()

        for key in ["count", "completedRounds", "target", "esmaCount", "tesbihatStep", "tesbihatCount", "tesbihatCompleted"] {
            defaults.set(0, forKey: key)
        }
        defaults.set(false, forKey: "tesbihatSkipped")
        defaults.set(DhikrLibrary.defaultKey, forKey: "selectedDhikrKey")
        defaults.removeObject(forKey: DhikrProgress.storageKey)
        defaults.removeObject(forKey: EsmaSession.storageKey)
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

    static func cancel() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [identifier])
    }
}
