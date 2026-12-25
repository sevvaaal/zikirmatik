//
//  zikirmatikApp.swift
//  zikirmatik
//
//  Created by sevval on 8.08.2026.
//

import SwiftUI
import SwiftData

@main
struct zikirmatikApp: App {
    init() {
        UserDefaults.standard.register(defaults: SettingsKey.defaults)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(for: [DhikrRecord.self, CustomDhikr.self, DailyStat.self, DhikrDay.self, LongGoal.self])
    }
}

private struct TodayKey: EnvironmentKey {
    static let defaultValue = AppDay.key()
}

extension EnvironmentValues {
    /// Bugünün gün numarası. Gün dönünce değişir ve açık ekranlar kendiliğinden yenilenir.
    var today: Int {
        get { self[TodayKey.self] }
        set { self[TodayKey.self] = newValue }
    }
}

struct RootView: View {
    @Environment(\.modelContext) private var modelContext
    @AppStorage(SettingsKey.theme) private var themeRaw = AppTheme.zumrut.rawValue
    @AppStorage(SettingsKey.keepAwake) private var keepAwake = true
    @AppStorage(SettingsKey.skyBackground) private var skyBackground = true
    @AppStorage(SettingsKey.dayStartHour) private var dayStartHour = 0
    @AppStorage("selectedTab") private var selectedTab = 0
    @AppStorage("hasSeenGuide") private var hasSeenGuide = false
    @Environment(\.scenePhase) private var scenePhase
    @State private var isGuidePresented = false
    /// Dakikada bir yenilenir; gün dönümü ve gökyüzü buna bakar.
    @State private var now = Date.now

    private var palette: Palette { (AppTheme(rawValue: themeRaw) ?? .zumrut).palette }

    var body: some View {
        TabView(selection: $selectedTab) {
            tab(CounterView(), "Zikir", "hand.tap.fill", 0)
            tab(TesbihatView(), "Tesbihat", "list.number", 1)
            tab(EsmaulHusnaView(), "Esmâ", "book.closed.fill", 2)
            tab(HistoryView(), "Geçmiş", "chart.bar.fill", 3)
            tab(SettingsView(), "Ayarlar", "gearshape.fill", 4)
        }
        .tint(palette.primary)
        .environment(\.palette, palette)
        .environment(\.locale, appLocale)
        .environment(\.today, AppDay.key(for: now, startHour: dayStartHour))
        .environment(\.skyMoment, skyBackground ? SkyMoment(now) : nil)
        .fullScreenCover(isPresented: $isGuidePresented, onDismiss: { hasSeenGuide = true }) {
            GuideView()
                .environment(\.palette, palette)
        }
        .task(id: scenePhase) {
            guard scenePhase == .active else { return }
            while !Task.isCancelled {
                now = .now
                let untilNextMinute = 60 - now.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 60)
                try? await Task.sleep(for: .seconds(untilNextMinute + 0.05))
            }
        }
        .background { ReminderSync(today: AppDay.key(for: now, startHour: dayStartHour)) }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            now = .now
        }
        .onAppear {
            DailyStats.migrate(in: modelContext)
            applyIdleTimer()
            if !hasSeenGuide {
                isGuidePresented = true
            }
        }
        .onChange(of: keepAwake) { _, _ in applyIdleTimer() }
        .onChange(of: selectedTab) { _, _ in applyIdleTimer() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { applyIdleTimer() }
        }
    }

    private func tab(_ view: some View, _ title: String, _ icon: String, _ index: Int) -> some View {
        view
            .environment(\.palette, skyBackground ? palette.onSky : palette)
            .toolbarBackground(palette.surface, for: .tabBar)
            .toolbarBackground(.visible, for: .tabBar)
            .tabItem { Label(title, systemImage: icon) }
            .tag(index)
    }

    private func applyIdleTimer() {
        // Yalnız sayaç sekmelerinde; Geçmiş ve Ayarlar açıkken pil harcamasın.
        UIApplication.shared.isIdleTimerDisabled = keepAwake && selectedTab < 3
    }
}

/// Hatırlatıcıyı ayarlara ve günün hedefine uyduran görünmez parça.
/// Ayrı durur ki her dokunuşta bütün sekmeler yeniden çizilmesin.
private struct ReminderSync: View {
    @Environment(\.scenePhase) private var scenePhase
    @Query private var stats: [DailyStat]
    @AppStorage(SettingsKey.reminderEnabled) private var isEnabled = false
    @AppStorage(SettingsKey.reminderMinutes) private var minutes = 21 * 60
    @AppStorage(SettingsKey.dailyGoal) private var dailyGoal = 100
    @AppStorage(SettingsKey.dayStartHour) private var dayStartHour = 0
    private let today: Int

    private struct State: Equatable {
        var isActive: Bool, isEnabled: Bool, minutes: Int, isGoalMet: Bool, today: Int, dayStart: Int
    }

    init(today: Int) {
        self.today = today
        _stats = Query(filter: #Predicate { $0.dayKey == today })
    }

    var body: some View {
        let state = State(
            isActive: scenePhase == .active, isEnabled: isEnabled, minutes: minutes,
            isGoalMet: (stats.first?.count ?? 0) >= dailyGoal, today: today, dayStart: dayStartHour
        )
        Color.clear.task(id: state) {
            guard state.isActive else { return }
            await Reminder.sync(isEnabled: state.isEnabled, minutes: state.minutes, isGoalMet: state.isGoalMet)
        }
    }
}
