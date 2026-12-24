import SwiftUI
import SwiftData

struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.palette) private var palette

    @AppStorage(SettingsKey.theme) private var themeRaw = AppTheme.zumrut.rawValue
    @AppStorage(SettingsKey.haptics) private var haptics = true
    @AppStorage(SettingsKey.completionSound) private var completionSound = true
    @AppStorage(SettingsKey.tapSound) private var tapSound = false
    @AppStorage(SettingsKey.keepAwake) private var keepAwake = true
    @AppStorage(SettingsKey.dailyGoal) private var dailyGoal = 100
    @AppStorage(SettingsKey.reminderEnabled) private var reminderEnabled = false
    @AppStorage(SettingsKey.reminderMinutes) private var reminderMinutes = 21 * 60

    @State private var isClearPresented = false
    @State private var isPermissionDeniedPresented = false
    @State private var isGuidePresented = false

    private let goalPresets = [33, 99, 100, 300, 500, 1000]

    private var selectedTheme: AppTheme { AppTheme(rawValue: themeRaw) ?? .zumrut }

    private var goalOptions: [Int] {
        goalPresets.contains(dailyGoal) ? goalPresets : (goalPresets + [dailyGoal]).sorted()
    }

    private var reminderTime: Binding<Date> {
        Binding {
            Calendar.current.date(bySettingHour: reminderMinutes / 60, minute: reminderMinutes % 60, second: 0, of: .now) ?? .now
        } set: { date in
            let components = Calendar.current.dateComponents([.hour, .minute], from: date)
            reminderMinutes = (components.hour ?? 0) * 60 + (components.minute ?? 0)
        }
    }

    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ScreenHeader(title: "Ayarlar", subtitle: "Zikirmatik \(appVersion)") {
                        EmptyView()
                    }
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 8, leading: 20, bottom: 0, trailing: 20))
                .listRowSeparator(.hidden)

                Section("Tema") {
                    HStack(spacing: 18) {
                        ForEach(AppTheme.allCases) { theme in
                            Button {
                                themeRaw = theme.rawValue
                            } label: {
                                ZStack {
                                    Circle()
                                        .fill(theme.primary)
                                        .frame(width: 38, height: 38)
                                    if selectedTheme == theme {
                                        Image(systemName: "checkmark")
                                            .font(.footnote.weight(.bold))
                                            .foregroundStyle(palette.surface)
                                    }
                                }
                                .overlay(
                                    Circle().stroke(palette.accent, lineWidth: selectedTheme == theme ? 2 : 0)
                                        .padding(-3)
                                )
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(theme.label)
                            .accessibilityAddTraits(selectedTheme == theme ? .isSelected : [])
                        }
                        Spacer()
                    }
                    .padding(.vertical, 6)
                }

                Section("Geri bildirim") {
                    Toggle("Titreşim", isOn: $haptics)
                    Toggle("Tur tamamlanınca ses", isOn: $completionSound)
                    Toggle("Her dokunuşta tık sesi", isOn: $tapSound)
                }

                Section {
                    Toggle("Ekran açık kalsın", isOn: $keepAwake)
                } footer: {
                    Text("Zikir çekerken ekran kendiliğinden kararmaz.")
                }

                Section {
                    Picker("Günlük hedef", selection: $dailyGoal) {
                        ForEach(goalOptions, id: \.self) { goal in
                            Text("\(goal)").tag(goal)
                        }
                    }
                } footer: {
                    Text("Geçmiş sekmesindeki ilerleme halkası ve seri bu hedefe göre hesaplanır.")
                }

                Section {
                    Toggle("Günlük hatırlatıcı", isOn: $reminderEnabled)
                    if reminderEnabled {
                        DatePicker("Saat", selection: reminderTime, displayedComponents: .hourAndMinute)
                            .environment(\.locale, appLocale)
                    }
                } footer: {
                    Text("Her gün seçtiğin saatte bir bildirim gelir.")
                }

                Section("Yardım") {
                    Button {
                        isGuidePresented = true
                    } label: {
                        Label("Kullanım kılavuzu", systemImage: "book")
                    }
                }

                Section {
                    Button(role: .destructive) {
                        isClearPresented = true
                    } label: {
                        Label("Tüm verileri sil", systemImage: "trash")
                    }
                } footer: {
                    Text("Tur kayıtları, günlük toplamlar ve eklediğin zikirler silinir. Ayarlar korunur.")
                }

            }
            .listRowBackground(palette.surface)
            .scrollContentBackground(.hidden)
            .contentMargins(.top, 0, for: .scrollContent)
            .background(palette.background)
            .toolbar(.hidden, for: .navigationBar)
            .confirmationDialog("Tüm veriler silinsin mi?", isPresented: $isClearPresented, titleVisibility: .visible) {
                Button("Sil", role: .destructive) { clearAllData() }
                Button("Vazgeç", role: .cancel) {}
            }
            .alert("Bildirim izni yok", isPresented: $isPermissionDeniedPresented) {
                Button("Ayarları aç") { openSystemSettings() }
                Button("Tamam", role: .cancel) {}
            } message: {
                Text("Hatırlatıcı için iOS Ayarlar'dan bu uygulamaya bildirim izni vermen gerekiyor.")
            }
            .sheet(isPresented: $isGuidePresented) {
                GuideView()
            }
            .onChange(of: reminderEnabled) { _, _ in syncReminder() }
            .onChange(of: reminderMinutes) { _, _ in syncReminder() }
        }
        .tint(palette.primary)
    }

    private func syncReminder() {
        guard reminderEnabled else {
            Reminder.cancel()
            return
        }
        Task {
            let granted = await Reminder.schedule(minutesFromMidnight: reminderMinutes)
            if !granted {
                reminderEnabled = false
                isPermissionDeniedPresented = true
            }
        }
    }

    private func clearAllData() {
        try? modelContext.delete(model: DhikrRecord.self)
        try? modelContext.delete(model: DailyStat.self)
        try? modelContext.delete(model: CustomDhikr.self)
        UserDefaults.standard.set(0, forKey: "count")
        UserDefaults.standard.set(0, forKey: "completedRounds")
        UserDefaults.standard.set(0, forKey: "esmaCount")
        UserDefaults.standard.set(0, forKey: "tesbihatStep")
        UserDefaults.standard.set(0, forKey: "tesbihatCount")
        UserDefaults.standard.set(0, forKey: "tesbihatCompleted")
        UserDefaults.standard.set(DhikrLibrary.defaultKey, forKey: "selectedDhikrKey")
        UserDefaults.standard.set(0, forKey: "target")
    }

    private func openSystemSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}

#Preview {
    SettingsView()
        .modelContainer(for: [DhikrRecord.self, DailyStat.self, CustomDhikr.self], inMemory: true)
}
