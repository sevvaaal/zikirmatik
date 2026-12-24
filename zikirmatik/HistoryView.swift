import SwiftUI
import SwiftData
import Charts

struct HistoryView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.palette) private var palette
    @Query(sort: \DhikrRecord.date, order: .reverse) private var records: [DhikrRecord]
    @Query(sort: \DailyStat.day, order: .reverse) private var stats: [DailyStat]
    @AppStorage(SettingsKey.dailyGoal) private var dailyGoal = 100
    @State private var isClearPresented = false

    private struct DayGroup: Identifiable {
        let day: Date
        let records: [DhikrRecord]
        var id: Date { day }
    }

    private var todayCount: Int {
        guard let first = stats.first, Calendar.current.isDateInToday(first.day) else { return 0 }
        return first.count
    }

    private var totalCount: Int { stats.reduce(0) { $0 + $1.count } }
    private var subtitle: String {
        Date.now.formatted(.dateTime.day().month(.wide).weekday(.wide).locale(appLocale))
    }
    private var streak: Int { DailyStats.streak(stats) }

    private var last7Days: [(day: Date, count: Int)] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        return (0..<7).reversed().map { offset in
            let day = calendar.date(byAdding: .day, value: -offset, to: today)!
            let count = stats.first { calendar.isDate($0.day, inSameDayAs: day) }?.count ?? 0
            return (day, count)
        }
    }

    private var groups: [DayGroup] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: records) { calendar.startOfDay(for: $0.date) }
        return grouped.keys.sorted(by: >).map { DayGroup(day: $0, records: grouped[$0]!) }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ScreenHeader(title: "Geçmiş", subtitle: subtitle) {
                        if !records.isEmpty {
                            Button {
                                isClearPresented = true
                            } label: {
                                Label("Temizle", systemImage: "trash")
                            }
                            .buttonStyle(PillButtonStyle())
                        }
                    }
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 8, leading: 20, bottom: 8, trailing: 20))
                .listRowSeparator(.hidden)

                Section {
                    HStack(spacing: 10) {
                        StatTile(title: "Bugün", value: "\(todayCount)")
                        StatTile(title: "Seri", value: "\(streak)", unit: "gün")
                        StatTile(title: "Toplam", value: "\(totalCount)")
                    }
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
                .listRowSeparator(.hidden)

                Section {
                    goalCard
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
                .listRowSeparator(.hidden)

                Section {
                    chartCard
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
                .listRowSeparator(.hidden)

                if groups.isEmpty {
                    Section("Kayıtlar") {
                        Text("Henüz kayıt yok. Hedefe ulaşınca, sınırsız modda ise sayacı sıfırlayınca ya da zikir değiştirince burada görünür.")
                            .font(.subheadline)
                            .foregroundStyle(palette.muted)
                            .listRowBackground(palette.surface)
                    }
                } else {
                    ForEach(groups) { group in
                        Section {
                            ForEach(group.records) { record in
                                recordRow(record)
                            }
                            .onDelete { offsets in
                                delete(from: group, at: offsets)
                            }
                        } header: {
                            Text(dayLabel(group.day))
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .contentMargins(.top, 0, for: .scrollContent)
            .background(palette.background)
            .toolbar(.hidden, for: .navigationBar)
            .confirmationDialog("Tamamlanan tur kayıtları silinsin mi? Günlük toplamlar korunur.", isPresented: $isClearPresented, titleVisibility: .visible) {
                Button("Kayıtları sil", role: .destructive) { clearRecords() }
                Button("Vazgeç", role: .cancel) {}
            }
        }
        .tint(palette.primary)
    }

    // MARK: - Kartlar

    private var goalCard: some View {
        let progress = dailyGoal > 0 ? min(Double(todayCount) / Double(dailyGoal), 1) : 0
        return HStack(spacing: 16) {
            ZStack {
                Circle()
                    .stroke(palette.line, lineWidth: 6)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(palette.accent, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.easeOut(duration: 0.4), value: progress)
                Text("\(Int(progress * 100))%")
                    .font(.serif(.caption, .semibold))
                    .foregroundStyle(palette.ink)
                    .monospacedDigit()
            }
            .frame(width: 60, height: 60)

            VStack(alignment: .leading, spacing: 3) {
                Text("Günlük hedef")
                    .font(.serif(.headline, .medium))
                    .foregroundStyle(palette.ink)
                Text("\(todayCount) / \(dailyGoal)")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(palette.muted)
                if todayCount >= dailyGoal {
                    Label("Bugünkü hedef tamamlandı", systemImage: "checkmark.seal.fill")
                        .font(.caption)
                        .foregroundStyle(palette.accent)
                } else {
                    Text("\(dailyGoal - todayCount) zikir kaldı")
                        .font(.caption)
                        .foregroundStyle(palette.muted)
                }
            }
            Spacer()
        }
        .padding(16)
        .card()
    }

    private var chartCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Son 7 gün")
                .font(.serif(.headline, .medium))
                .foregroundStyle(palette.ink)

            Chart {
                ForEach(last7Days, id: \.day) { item in
                    BarMark(
                        x: .value("Gün", item.day, unit: .day),
                        y: .value("Zikir", item.count)
                    )
                    .foregroundStyle(palette.primary)
                    .cornerRadius(4)
                }
                RuleMark(y: .value("Hedef", dailyGoal))
                    .foregroundStyle(palette.accent)
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .day)) { _ in
                    AxisValueLabel(format: .dateTime.weekday(.abbreviated).locale(appLocale))
                        .foregroundStyle(palette.muted)
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading) { _ in
                    AxisGridLine().foregroundStyle(palette.line)
                    AxisValueLabel().foregroundStyle(palette.muted)
                }
            }
            .frame(height: 150)
        }
        .padding(16)
        .card()
    }

    private func recordRow(_ record: DhikrRecord) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(record.name)
                    .font(.serif(.headline, .medium))
                    .foregroundStyle(palette.ink)
                Text(record.date.formatted(.dateTime.hour().minute().locale(appLocale)))
                    .font(.caption)
                    .foregroundStyle(palette.muted)
            }
            Spacer()
            if !record.arabic.isEmpty {
                Text(record.arabic)
                    .font(.arabic(18))
                    .foregroundStyle(palette.muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .frame(maxWidth: 130, alignment: .trailing)
            }
            Text("\(record.count)")
                .font(.serif(.title3, .semibold))
                .foregroundStyle(palette.primary)
                .monospacedDigit()
        }
        .listRowBackground(palette.surface)
    }

    // MARK: - Yardımcılar

    private func dayLabel(_ day: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(day) { return "Bugün" }
        if calendar.isDateInYesterday(day) { return "Dün" }
        return day.formatted(.dateTime.day().month(.wide).weekday(.wide).locale(appLocale))
    }

    private func delete(from group: DayGroup, at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(group.records[index])
        }
    }

    private func clearRecords() {
        try? modelContext.delete(model: DhikrRecord.self)
    }
}

#Preview {
    HistoryView()
        .modelContainer(for: [DhikrRecord.self, DailyStat.self], inMemory: true)
}
