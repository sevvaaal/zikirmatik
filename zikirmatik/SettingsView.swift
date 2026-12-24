import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.palette) private var palette
    @Environment(\.scenePhase) private var scenePhase

    @AppStorage(SettingsKey.theme) private var themeRaw = AppTheme.zumrut.rawValue
    @AppStorage(SettingsKey.haptics) private var haptics = true
    @AppStorage(SettingsKey.completionSound) private var completionSound = true
    @AppStorage(SettingsKey.tapSound) private var tapSound = false
    @AppStorage(SettingsKey.keepAwake) private var keepAwake = true
    @AppStorage(SettingsKey.dailyGoal) private var dailyGoal = 100
    @AppStorage(SettingsKey.reminderEnabled) private var reminderEnabled = false
    @AppStorage(SettingsKey.reminderMinutes) private var reminderMinutes = 21 * 60

    @AppStorage(SettingsKey.dayStartHour) private var dayStartHour = 0
    @AppStorage(SettingsKey.skyBackground) private var skyBackground = true

    @State private var isReminderBlocked = false
    @State private var exportDocument: BackupDocument?
    @State private var isExportPresented = false
    @State private var isImportPresented = false
    @State private var pendingBackup: Backup?
    @State private var backupMessage: String?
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
                .listRowInsets(EdgeInsets(top: 8, leading: 4, bottom: 16, trailing: 4))
                .listRowSeparator(.hidden)

                Group {
                    Section {
                        HStack(alignment: .top, spacing: 0) {
                            ForEach(AppTheme.allCases) { theme in
                                themeSwatch(theme)
                            }
                        }
                        .padding(.vertical, 6)
                        .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
                        Toggle("Saate göre gökyüzü", isOn: $skyBackground)
                    } header: {
                        Text("Tema")
                            .foregroundStyle(palette.muted)
                    } footer: {
                        Text("Zemin gün doğumundan geceye renk değiştirir. Konum istemez, saatler yaklaşıktır.")
                            .foregroundStyle(palette.muted)
                    }

                    Section {
                        Toggle("Titreşim", isOn: $haptics)
                        Toggle("Tur tamamlanınca ses", isOn: $completionSound)
                        Toggle("Her dokunuşta tık sesi", isOn: $tapSound)
                    } header: {
                        Text("Geri bildirim")
                            .foregroundStyle(palette.muted)
                    }

                    Section {
                        Toggle("Ekran açık kalsın", isOn: $keepAwake)
                    } footer: {
                        Text("Zikir, Tesbihat ve Esmâ sekmelerinde ekran kendiliğinden kararmaz.")
                            .foregroundStyle(palette.muted)
                    }

                    Section {
                        Picker("Günlük hedef", selection: $dailyGoal) {
                            ForEach(goalOptions, id: \.self) { goal in
                                Text("\(goal)").tag(goal)
                            }
                        }
                    } footer: {
                        Text("Geçmiş sekmesindeki halka bu sayıya göre dolar.")
                            .foregroundStyle(palette.muted)
                    }

                    Section {
                        Picker("Gün başlangıcı", selection: $dayStartHour) {
                            ForEach(0..<6) { hour in
                                Text(hour == 0 ? "Gece yarısı" : "0\(hour):00").tag(hour)
                            }
                        }
                    } footer: {
                        Text("Gece geç saatte çekiyorsan ileri al; o saate kadar çektiklerin önceki güne yazılır, serin bölünmez.")
                            .foregroundStyle(palette.muted)
                    }

                    Section {
                        Toggle("Günlük hatırlatıcı", isOn: $reminderEnabled)
                        if reminderEnabled {
                            DatePicker("Saat", selection: reminderTime, displayedComponents: .hourAndMinute)
                                .environment(\.locale, appLocale)
                            if isReminderBlocked {
                                Button {
                                    openSystemSettings()
                                } label: {
                                    Label("Bildirim izni kapalı, hatırlatıcı gelmez. iOS Ayarlar'ı aç", systemImage: "exclamationmark.triangle.fill")
                                }
                            }
                        }
                    } footer: {
                        Text("Her gün seçtiğin saatte bir bildirim gelir.")
                            .foregroundStyle(palette.muted)
                    }

                    Section {
                        Button {
                            exportBackup()
                        } label: {
                            Label("Yedek al", systemImage: "square.and.arrow.up")
                        }
                        Button {
                            isImportPresented = true
                        } label: {
                            Label("Yedekten geri yükle", systemImage: "square.and.arrow.down")
                        }
                    } header: {
                        Text("Yedek")
                            .foregroundStyle(palette.muted)
                    } footer: {
                        Text("Kayıtların, zikirlerin, hedeflerin ve ayarların tek dosyaya yazılır. Telefon değiştirirsen o dosyadan geri yüklersin.")
                            .foregroundStyle(palette.muted)
                    }

                    Section {
                        Button {
                            isGuidePresented = true
                        } label: {
                            Label("Kullanım kılavuzu", systemImage: "book")
                        }
                    } header: {
                        Text("Yardım")
                            .foregroundStyle(palette.muted)
                    }

                    Section {
                        Button(role: .destructive) {
                            isClearPresented = true
                        } label: {
                            Label("Tüm verileri sil", systemImage: "trash")
                        }
                    } footer: {
                        Text("Tur kayıtları, günlük toplamlar, uzun vadeli hedefler ve eklediğin zikirler silinir. Ayarlar korunur.")
                            .foregroundStyle(palette.muted)
                    }
                }
                .listRowBackground(palette.surface)
            }
            .scrollContentBackground(.hidden)
            .contentMargins(.top, 0, for: .scrollContent)
            .background { SkyBackground(showsStars: false) }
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
            .fileExporter(
                isPresented: $isExportPresented,
                document: exportDocument,
                contentType: .json,
                defaultFilename: "Zikirmatik yedek \(AppDay.key(startHour: 0))"
            ) { result in
                if case .failure = result { backupMessage = "Yedek kaydedilemedi." }
            }
            .fileImporter(isPresented: $isImportPresented, allowedContentTypes: [.json]) { readBackup($0) }
            .confirmationDialog("Yedek geri yüklensin mi?", isPresented: isPresented($pendingBackup), titleVisibility: .visible, presenting: pendingBackup) { backup in
                Button("Geri yükle", role: .destructive) { restore(backup) }
                Button("Vazgeç", role: .cancel) {}
            } message: { backup in
                Text("\(backup.createdAt.formatted(.dateTime.day().month(.wide).year().locale(appLocale))) tarihli yedekte \(backup.days.count) gün ve \(backup.records.count) kayıt var. Bu telefondaki veriler ve ayarlar silinip yerine bunlar gelir.")
            }
            .alert(backupMessage ?? "", isPresented: isPresented($backupMessage)) {
                Button("Tamam", role: .cancel) {}
            }
            .task(id: scenePhase) {
                guard scenePhase == .active else { return }
                isReminderBlocked = await Reminder.isBlocked()
            }
            .onChange(of: reminderEnabled) { _, _ in syncReminder() }
            .onChange(of: reminderMinutes) { _, _ in syncReminder() }
        }
        .tint(palette.primary)
    }

    private func themeSwatch(_ theme: AppTheme) -> some View {
        let isSelected = selectedTheme == theme
        return Button {
            themeRaw = theme.rawValue
        } label: {
            VStack(spacing: 8) {
                ZStack {
                    // Resmin çevresinde pay var; taş, çerçevenin içini dolduracak boyda çizilir.
                    Image("tema-\(theme.rawValue)")
                        .resizable()
                        .frame(width: 48, height: 48)
                    if isSelected {
                        Image(systemName: "checkmark")
                            .font(.footnote.weight(.bold))
                            .foregroundStyle(.white)
                            .shadow(color: .black.opacity(0.45), radius: 1.5)
                    }
                }
                .frame(width: 38, height: 38)
                .overlay(
                    Circle().stroke(palette.accent, lineWidth: isSelected ? 2 : 0)
                        .padding(-4)
                )
                Text(theme.label)
                    .font(.caption)
                    .foregroundStyle(isSelected ? palette.ink : palette.muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .dynamicTypeSize(...DynamicTypeSize.xLarge)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(theme.label)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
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

    private func isPresented<T>(_ item: Binding<T?>) -> Binding<Bool> {
        Binding { item.wrappedValue != nil } set: { if !$0 { item.wrappedValue = nil } }
    }

    private func exportBackup() {
        do {
            exportDocument = BackupDocument(data: try Backup(from: modelContext).encoded())
            isExportPresented = true
        } catch {
            backupMessage = "Yedek hazırlanamadı."
        }
    }

    private func readBackup(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            let isScoped = url.startAccessingSecurityScopedResource()
            defer { if isScoped { url.stopAccessingSecurityScopedResource() } }
            pendingBackup = try Backup.decode(Data(contentsOf: url))
        } catch Backup.Failure.newerVersion {
            backupMessage = "Bu yedek uygulamanın daha yeni bir sürümünden. Önce uygulamayı güncelle."
        } catch {
            backupMessage = "Bu dosya bir Zikirmatik yedeği değil ya da bozuk."
        }
    }

    private func restore(_ backup: Backup) {
        do {
            try backup.restore(in: modelContext)
            backupMessage = "Yedek geri yüklendi."
        } catch {
            backupMessage = "Geri yüklenemedi, verilerin olduğu gibi duruyor."
        }
    }

    private func clearAllData() {
        try? AppData.clear(in: modelContext)
    }

    private func openSystemSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}

#Preview {
    SettingsView()
        .modelContainer(for: [DhikrRecord.self, DailyStat.self, CustomDhikr.self, LongGoal.self], inMemory: true)
}
