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
            for: DhikrRecord.self, CustomDhikr.self, DailyStat.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
    }

    private func day(_ offset: Int) -> Date {
        let calendar = Calendar.current
        return calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: .now))!
    }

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

    @Test("Seri kesintisiz günleri sayar")
    func streakStopsAtGap() {
        let stats = [0, -1, -2, -4].map { DailyStat(day: day($0), count: 10) }
        #expect(DailyStats.streak(stats) == 3)
    }

    @Test("Bugün henüz çekilmediyse seri dünden sürer")
    func streakSurvivesUntilTonight() {
        let stats = [DailyStat(day: day(0), count: 0), DailyStat(day: day(-1), count: 5)]
        #expect(DailyStats.streak(stats) == 1)
        #expect(DailyStats.streak([DailyStat(day: day(-2), count: 5)]) == 0)
    }
}
