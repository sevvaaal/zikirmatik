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
        .modelContainer(for: [DhikrRecord.self, CustomDhikr.self, DailyStat.self])
    }
}

struct RootView: View {
    @AppStorage(SettingsKey.theme) private var themeRaw = AppTheme.zumrut.rawValue
    @AppStorage(SettingsKey.keepAwake) private var keepAwake = true
    @AppStorage("selectedTab") private var selectedTab = 0
    @AppStorage("hasSeenGuide") private var hasSeenGuide = false
    @Environment(\.scenePhase) private var scenePhase
    @State private var isGuidePresented = false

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
        .fullScreenCover(isPresented: $isGuidePresented, onDismiss: { hasSeenGuide = true }) {
            GuideView()
                .environment(\.palette, palette)
        }
        .onAppear {
            applyIdleTimer()
            if !hasSeenGuide {
                isGuidePresented = true
            }
        }
        .onChange(of: keepAwake) { _, _ in applyIdleTimer() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { applyIdleTimer() }
        }
    }

    private func tab(_ view: some View, _ title: String, _ icon: String, _ index: Int) -> some View {
        view
            .toolbarBackground(palette.surface, for: .tabBar)
            .toolbarBackground(.visible, for: .tabBar)
            .tabItem { Label(title, systemImage: icon) }
            .tag(index)
    }

    private func applyIdleTimer() {
        UIApplication.shared.isIdleTimerDisabled = keepAwake
    }
}
