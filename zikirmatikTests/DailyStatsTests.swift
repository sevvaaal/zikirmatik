import Foundation
import SwiftData
import Testing
@testable import zikirmatik

@MainActor
@Suite("Günlük kayıtlar")
struct DailyStatsTests {
    private let container: ModelContainer

    init() throws {
        container = try ModelContainer(
            for: DhikrRecord.self, CustomDhikr.self, DailyStat.self, DhikrDay.self, LongGoal.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
    }

    private let today = 20260301

    @Test("Aynı günün dokunuşları tek kayıtta toplanır, eksiye düşmez")
    func addsToSingleDay() throws {
        let context = container.mainContext
        DailyStats.add(1, in: context)
        DailyStats.add(1, in: context)
        DailyStats.add(-1, in: context)
        let stats = try context.fetch(FetchDescriptor<DailyStat>())
        #expect(stats.map(\.count) == [1])
        DailyStats.add(-5, in: context)
        #expect(stats.first?.count == 0)
    }

    @Test("Tüm veriler silindikten sonra çekilenler kaydedilir")
    func countingAfterClearIsSaved() throws {
        let suite = "zikirmatik-test-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(12, forKey: "count")
        defaults.set(EsmaSession.encode([3: 9]), forKey: EsmaSession.storageKey)

        let context = container.mainContext
        DailyStats.add(1, in: context)
        context.insert(DhikrRecord(name: "Deneme", count: 33))
        context.insert(CustomDhikr(name: "Deneme"))
        try context.save()

        try AppData.clear(in: context, defaults: defaults)
        #expect(defaults.integer(forKey: "count") == 0)
        #expect(defaults.data(forKey: EsmaSession.storageKey) == nil)

        DailyStats.add(1, in: context)
        DailyStats.add(1, in: context)
        try context.save()

        // Ekrandaki nesneleri değil, gerçekten kaydedileni oku.
        let stored = ModelContext(container)
        #expect(try stored.fetch(FetchDescriptor<DailyStat>()).map(\.count) == [2])
        #expect(try stored.fetchCount(FetchDescriptor<DhikrRecord>()) == 0)
        #expect(try stored.fetchCount(FetchDescriptor<CustomDhikr>()) == 0)
    }

    @Test("Seri kesintisiz günleri sayar, ay başında kopmaz")
    func streakStopsAtGap() {
        let stats = [20260301, 20260228, 20260227, 20260225].map { DailyStat(dayKey: $0, count: 10) }
        #expect(DailyStats.streak(stats, today: today) == 3)
    }

    @Test("Bugün henüz çekilmediyse seri dünden sürer")
    func streakSurvivesUntilTonight() {
        let stats = [DailyStat(dayKey: today, count: 0), DailyStat(dayKey: 20260228, count: 5)]
        #expect(DailyStats.streak(stats, today: today) == 1)
        #expect(DailyStats.streak([DailyStat(dayKey: 20260227, count: 5)], today: today) == 0)
    }

    @Test("Eski kayıtlar gün numarası alır, aynı güne düşenler birleşir")
    func migratesLegacyDays() throws {
        let context = container.mainContext
        let midnight = Calendar.current.startOfDay(for: AppDay.date(20261224))
        // İkincisi üç saat batıdaki bir yerde açılmış aynı gün.
        for (day, count) in [(midnight, 40), (midnight.addingTimeInterval(3 * 3600), 5), (midnight.addingTimeInterval(-86_400), 7)] {
            let stat = DailyStat(dayKey: 0, count: count)
            stat.day = day
            context.insert(stat)
        }
        DailyStats.migrate(in: context)
        let stats = try context.fetch(FetchDescriptor<DailyStat>(sortBy: [SortDescriptor(\.dayKey)]))
        #expect(stats.map(\.dayKey) == [20261223, 20261224])
        #expect(stats.map(\.count) == [7, 45])
    }

    @Test("Uzun vadeli hedef yalnız kendi zikrini sayar")
    func longGoalCountsItsDhikr() throws {
        let context = container.mainContext
        let goal = LongGoal(dhikrKey: "preset:salavat", name: "Salavat", amount: 1000, startKey: 20261224, endKey: 20270102)
        context.insert(goal)
        LongGoals.add(100, for: "preset:salavat", in: context)
        LongGoals.add(50, for: "preset:serbest", in: context)
        LongGoals.add(-1, for: "preset:salavat", in: context)
        #expect(goal.done == 99)
        goal.createdAt = .distantPast
        LongGoals.withdraw(DhikrRecord(name: "Salavat", count: 40, dhikrKey: "preset:salavat", dayKey: 20261223), in: context)
        #expect(goal.done == 99)
        LongGoals.withdraw(DhikrRecord(name: "Salavat", count: 40, dhikrKey: "preset:salavat", dayKey: 20261224), in: context)
        #expect(goal.done == 59)
        LongGoals.add(40, for: "preset:salavat", in: context)
        #expect(goal.daysLeft(today: 20261224) == 10)
        #expect(goal.dailyNeed(today: 20261224) == 91)
        #expect(goal.daysLeft(today: 20270102) == 1)
        #expect(goal.dailyNeed(today: 20270103) == nil)
    }

    @Test("Yedek alınıp geri yüklenince her şey aynı olur")
    func backupRoundTrip() throws {
        let suite = "zikirmatik-test-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let context = container.mainContext
        let custom = CustomDhikr(name: "Yâ Latîf", target: 129)
        context.insert(custom)
        context.insert(DhikrRecord(name: "Yâ Latîf", count: 129, isManual: true))
        context.insert(DailyStat(dayKey: 20261224, count: 129))
        context.insert(DhikrDay(dayKey: 20261224, dhikrKey: DhikrLibrary.key(for: custom), count: 129))
        context.insert(LongGoal(dhikrKey: DhikrLibrary.key(for: custom), name: "Yâ Latîf", amount: 5000, done: 129, startKey: 20261224, endKey: 20270101))
        try context.save()
        let key = DhikrLibrary.key(for: custom)
        defaults.set(key, forKey: "selectedDhikrKey")
        defaults.set(17, forKey: "count")
        defaults.set(false, forKey: SettingsKey.haptics)
        let data = try Backup(from: context, defaults: defaults).encoded()

        try AppData.clear(in: context, defaults: defaults)
        DailyStats.add(3, on: 20261225, in: context)
        defaults.set(99, forKey: "esmaCount")
        defaults.set(true, forKey: SettingsKey.haptics)
        try Backup.decode(data).restore(in: context, defaults: defaults)

        let stored = ModelContext(container)
        #expect(try stored.fetch(FetchDescriptor<DailyStat>()).map(\.dayKey) == [20261224])
        #expect(try stored.fetch(FetchDescriptor<DhikrRecord>()).first?.isManual == true)
        #expect(try stored.fetch(FetchDescriptor<LongGoal>()).first?.done == 129)
        #expect(try stored.fetch(FetchDescriptor<DhikrDay>()).map(\.count) == [129])
        #expect(DhikrLibrary.resolve(key, customs: try stored.fetch(FetchDescriptor<CustomDhikr>())).name == "Yâ Latîf")
        #expect(defaults.string(forKey: "selectedDhikrKey") == key)
        #expect(defaults.integer(forKey: "count") == 17)
        #expect(defaults.integer(forKey: "esmaCount") == 0)
        #expect(defaults.object(forKey: SettingsKey.haptics) as? Bool == false)
    }

    @Test("Dün yarım kalan sayım bugün geri alınınca bugünkü başka zikir eksilmez")
    func undoHitsTheRightDay() throws {
        let context = container.mainContext
        DailyStats.add(20, for: "a", on: 20260228, in: context)
        DailyStats.add(10, for: "b", on: today, in: context)
        DailyStats.undo(for: "a", in: context)
        let stats = try context.fetch(FetchDescriptor<DailyStat>())
        #expect(DailyStats.count(on: 20260228, in: stats) == 19)
        #expect(DailyStats.count(on: today, in: stats) == 10)
        DailyStats.undo(for: "b", in: context)
        #expect(DailyStats.count(on: today, in: stats) == 9)
        let days = try context.fetch(FetchDescriptor<DhikrDay>(sortBy: [SortDescriptor(\.dayKey)]))
        #expect(days.map(\.count) == [19, 9])
    }

    @Test("Geri alma elle eklenen sayıya dokunmaz")
    func undoSkipsManualEntries() throws {
        let context = container.mainContext
        DailyStats.add(20, for: "a", on: 20260228, in: context)
        DailyStats.add(50, for: "a", on: today, in: context)
        context.insert(DhikrRecord(name: "A", count: 50, isManual: true, dhikrKey: "a", dayKey: today))
        DailyStats.undo(for: "a", in: context)
        let stats = try context.fetch(FetchDescriptor<DailyStat>())
        #expect(DailyStats.count(on: today, in: stats) == 50)
        #expect(DailyStats.count(on: 20260228, in: stats) == 19)
        DailyStats.add(1, for: "a", on: today, in: context)
        DailyStats.undo(for: "a", in: context)
        #expect(DailyStats.count(on: today, in: stats) == 50)
    }

    @Test("Silinen kayıt, adı değişen zikrin hedefinden düşer; sonradan konan hedefe dokunmaz")
    func withdrawMatchesKeyAndTime() {
        let context = container.mainContext
        let noon = AppDay.date(20261224)
        let record = DhikrRecord(name: "Yeni ad", count: 500, date: noon, isManual: true, dhikrKey: "custom:1", dayKey: 20261224)
        func goal(key: String = "custom:1", name: String = "Eski ad", createdAt: Date) -> LongGoal {
            let goal = LongGoal(dhikrKey: key, name: name, amount: 5000, done: 700, startKey: 20261224, endKey: 20270101, createdAt: createdAt)
            context.insert(goal)
            return goal
        }
        let before = goal(createdAt: noon.addingTimeInterval(-60))
        let after = goal(createdAt: noon.addingTimeInterval(60))
        let other = goal(key: "custom:2", name: "Yeni ad", createdAt: .distantPast)
        LongGoals.withdraw(record, in: context)
        #expect([before, after, other].map(\.done) == [200, 700, 700])
        // Anahtarı olmayan eski kayıtta ada bakılır.
        LongGoals.withdraw(DhikrRecord(name: "Yeni ad", count: 100, date: noon, dayKey: 20261224), in: context)
        #expect([before, after, other].map(\.done) == [200, 700, 600])
    }

    @Test("Günlük ihtiyaç gün içinde azalıp ertesi gün geri çıkmaz")
    func dailyNeedIsStable() {
        let goal = LongGoal(dhikrKey: "a", name: "A", amount: 10_000, startKey: 20261224, endKey: 20270201)
        #expect(goal.dailyNeed(today: 20261224) == 250)
        goal.done = 250
        #expect(goal.dailyNeed(today: 20261224, countedToday: 250) == 250)
        #expect(goal.dailyNeed(today: 20261225) == 250)
        // Hedef gün ortasında konduysa önceki çekilenler sayılmaz.
        #expect(goal.dailyNeed(today: 20261224, countedToday: 900) == 250)
    }

    @Test("Sayaçta bitmemiş ve sonu en yakın hedef görünür")
    func currentLongGoal() {
        func goal(_ key: String, done: Int, end: Int) -> LongGoal {
            LongGoal(dhikrKey: key, name: key, amount: 100, done: done, startKey: 20261201, endKey: end)
        }
        let near = goal("a", done: 5, end: 20270101)
        let goals = [goal("a", done: 1, end: 20270301), goal("a", done: 100, end: 20261226), goal("a", done: 2, end: 20261220), goal("b", done: 3, end: 20261225), near]
        #expect(LongGoals.current(for: "a", in: goals, today: 20261224) === near)
        #expect(LongGoals.current(for: "c", in: goals, today: 20261224) == nil)
    }

    @Test("Sürüm 1 yedeği geri yüklenir")
    func restoresVersion1Backup() throws {
        let suite = "zikirmatik-test-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = try PropertyListSerialization.data(fromPropertyList: ["count": 7], format: .xml, options: 0).base64EncodedString()
        let json = """
        {"version": 1, "createdAt": "2026-12-24T09:00:00Z", "customs": [], "preferences": "\(preferences)",
         "records": [{"name": "A", "arabic": "", "count": 33, "date": "2026-12-24T09:00:00Z", "isManual": true}],
         "days": [{"key": 20261224, "count": 33}],
         "goals": [{"dhikrKey": "a", "name": "A", "amount": 100, "done": 33, "startKey": 20261224, "endKey": 20270101}]}
        """
        try Backup.decode(Data(json.utf8)).restore(in: container.mainContext, defaults: defaults)
        let stored = ModelContext(container)
        let record = try #require(try stored.fetch(FetchDescriptor<DhikrRecord>()).first)
        #expect(record.dhikrKey.isEmpty)
        #expect(record.day == 20261224)
        #expect(try stored.fetch(FetchDescriptor<LongGoal>()).first?.createdAt == .distantPast)
        #expect(defaults.integer(forKey: "count") == 7)
    }

    @Test("Yabancı dosya yedek diye kabul edilmez")
    func rejectsForeignFile() {
        #expect(throws: (any Error).self) { try Backup.decode(Data("{\"a\": 1}".utf8)) }
    }
}

@MainActor
@Suite("Gün hesabı")
struct AppDayTests {
    private let istanbul = TimeZone(identifier: "Europe/Istanbul")!

    private func date(_ hour: Int, _ minute: Int, day: Int = 24) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = istanbul
        return calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    @Test("Gün gece yarısı döner")
    func midnight() {
        #expect(AppDay.key(for: date(23, 59), startHour: 0, timeZone: istanbul) == 20261224)
        #expect(AppDay.key(for: date(0, 0, day: 25), startHour: 0, timeZone: istanbul) == 20261225)
    }

    @Test("Gün geç başlıyorsa gece çekilenler önceki güne yazılır")
    func lateStart() {
        #expect(AppDay.key(for: date(2, 59, day: 25), startHour: 3, timeZone: istanbul) == 20261224)
        #expect(AppDay.key(for: date(3, 0, day: 25), startHour: 3, timeZone: istanbul) == 20261225)
    }

    @Test("Ay ve yıl geçişleri")
    func shifting() {
        #expect(AppDay.shift(20261231, by: 1) == 20270101)
        #expect(AppDay.shift(20280301, by: -1) == 20280229)
        #expect(AppDay.days(from: 20261224, to: 20270102) == 9)
    }
}

@MainActor
@Suite("Esmâ araması")
struct SearchTests {
    @Test("Şapkasız, küçük harfle ve ı/i farkı gözetmeden bulur", arguments: [("kabid", "El-Kâbıd"), ("RAHMAN", "Er-Rahmân"), ("vehhab", "El-Vehhâb"), ("KABID", "El-Kâbıd")])
    func finds(query: String, name: String) {
        #expect(esmaulHusnaList.contains { $0.name == name && $0.name.searchFolded.contains(query.searchFolded) })
    }
}
