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
    @AppStorage("themeColor") private var themeColorRaw = AppTheme.yesil.rawValue

    private var themeColor: Color {
        (AppTheme(rawValue: themeColorRaw) ?? .yesil).color
    }

    var body: some Scene {
        WindowGroup {
            TabView {
                ContentView()
                    .tabItem {
                        Label("Sayaç", systemImage: "hand.tap.fill")
                    }

                HistoryView()
                    .tabItem {
                        Label("Geçmiş", systemImage: "clock.arrow.circlepath")
                    }

                EsmaulHusnaView()
                    .tabItem {
                        Label("Esma-ül Hüsna", systemImage: "book.fill")
                    }

                SettingsView()
                    .tabItem {
                        Label("Ayarlar", systemImage: "gearshape.fill")
                    }
            }
            .tint(themeColor)
        }
        .modelContainer(for: DhikrRecord.self)
    }
}
