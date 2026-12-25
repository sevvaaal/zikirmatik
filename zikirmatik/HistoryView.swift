import SwiftUI
import SwiftData
import Charts

struct HistoryView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.palette) private var palette
    @Environment(\.today) private var today
    @Query(sort: \DhikrRecord.date, order: .reverse) private var records: [DhikrRecord]
    @Query(sort: \DailyStat.dayKey, order: .reverse) private var stats: [DailyStat]
    @Query(sort: \LongGoal.endKey) private var goals: [LongGoal]
    @Query private var dhikrDays: [DhikrDay]
    @AppStorage(SettingsKey.dailyGoal) private var dailyGoal = 100
    @State private var isClearPresented = false
    @State private var isGoalFormPresented = false
    @State private var goalToDelete: LongGoal?

    private struct DayGroup: Identifiable {
        let day: Int
        let records: [DhikrRecord]
        var id: Int { day }
    }

    private var todayCount: Int { DailyStats.count(on: today, in: stats) }

    private var totalCount: Int { stats.reduce(0) { $0 + $1.count } }
    private var subtitle: String {
        AppDay.date(today).formatted(.dateTime.day().month(.wide).weekday(.wide).locale(appLocale))
    }
    private var streak: Int { DailyStats.streak(stats, today: today) }

    private var last7Days: [(day: Date, count: Int)] {
        (0..<7).reversed().map { offset in
            let key = AppDay.shift(today, by: -offset)
            return (AppDay.date(key), DailyStats.count(on: key, in: stats))
        }
    }

    private var groups: [DayGroup] {
        let grouped = Dictionary(grouping: records, by: \.day)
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
                                HStack(spacing: 6) {
                                    Image(systemName: "trash")
                                    Text("Temizle")
                                }
                            }
                            .buttonStyle(PillButtonStyle())
                        }
                    }
                    .listRowInsets(EdgeInsets(top: 8, leading: 4, bottom: 8, trailing: 4))

                    summaryCard
                        .listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0))

                    chartCard
                        .listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0))
                }
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)

                Section {
                    ForEach(goals) { goal in
                        LongGoalRow(goal: goal, today: today, countedToday: countedToday(goal.dhikrKey))
                            .swipeActions(edge: .trailing) {
                                Button("Sil") { goalToDelete = goal }
                                    .tint(.red)
                            }
                    }
                    Button {
                        isGoalFormPresented = true
                    } label: {
                        Label("Hedef ekle", systemImage: "plus.circle.fill")
                            .font(.serif(.body, .medium))
                    }
                    .listRowBackground(palette.surface)
                } header: {
                    Text("Uzun vadeli hedefler")
                        .foregroundStyle(palette.muted)
                } footer: {
                    if goals.isEmpty {
                        Text("Örneğin 40 günde 10.000 salavat. Kaç kaldığını ve günde kaç çekmen gerektiğini gösterir.")
                            .foregroundStyle(palette.muted)
                    }
                }

                if groups.isEmpty {
                    Section {
                        Text("Henüz kayıt yok. Hedefe ulaşınca, sınırsız modda ise sayacı sıfırlayınca burada görünür.")
                            .font(.subheadline)
                            .foregroundStyle(palette.muted)
                            .listRowBackground(palette.surface)
                    } header: {
                        Text("Kayıtlar")
                            .foregroundStyle(palette.muted)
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
                                .foregroundStyle(palette.muted)
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .contentMargins(.top, 0, for: .scrollContent)
            .background { SkyBackground(showsStars: false) }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $isGoalFormPresented) { LongGoalForm(today: today) }
            .alert("Bu hedef silinsin mi?", isPresented: isGoalDeletePresented, presenting: goalToDelete) { goal in
                Button("Sil", role: .destructive) { modelContext.delete(goal) }
                Button("Vazgeç", role: .cancel) {}
            } message: { _ in
                Text("İlerlemesi de silinir.")
            }
            .confirmationDialog("Tamamlanan tur kayıtları silinsin mi? Günlük toplamlar korunur.", isPresented: $isClearPresented, titleVisibility: .visible) {
                Button("Kayıtları sil", role: .destructive) { clearRecords() }
                Button("Vazgeç", role: .cancel) {}
            }
        }
        .tint(palette.primary)
    }

    // MARK: - Kartlar

    /// Bugünün ilerlemesi önde; seri ve toplam altında ikincil bilgi olarak durur.
    private var summaryCard: some View {
        let progress = dailyGoal > 0 ? min(Double(todayCount) / Double(dailyGoal), 1) : 0
        return VStack(spacing: 14) {
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Bugün")
                        .font(.serif(.headline, .medium))
                        .foregroundStyle(palette.muted)
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(todayCount.formatted(.number.locale(appLocale)))
                            .font(.serif(.largeTitle, .bold))
                            .foregroundStyle(palette.ink)
                        Text("/ \(dailyGoal.formatted(.number.locale(appLocale)))")
                            .font(.serif(.title3, .regular))
                            .foregroundStyle(palette.muted)
                    }
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    if todayCount >= dailyGoal {
                        Label("Günlük hedef tamamlandı", systemImage: "checkmark.seal.fill")
                            .font(.subheadline)
                            .foregroundStyle(palette.primary)
                    } else {
                        Text("Hedefe \((dailyGoal - todayCount).formatted(.number.locale(appLocale))) zikir kaldı")
                            .font(.subheadline)
                            .foregroundStyle(palette.muted)
                    }
                }
                Spacer(minLength: 0)
                ZStack {
                    Circle()
                        .stroke(palette.line, lineWidth: 7)
                    Circle()
                        .trim(from: 0, to: progress)
                        .stroke(palette.primary, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(.easeOut(duration: 0.4), value: progress)
                    Text("%\(Int(progress * 100))")
                        .font(.serif(.subheadline, .semibold))
                        .foregroundStyle(palette.ink)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .padding(10)
                }
                .padding(3.5) // çizginin yarısı; halka kartın kenar hizasını taşmasın
                .frame(width: 80, height: 80)
            }
            .accessibilityElement(children: .combine)

            Rectangle()
                .fill(palette.line)
                .frame(height: 1)

            ViewThatFits(in: .horizontal) {
                HStack {
                    fact("Seri", "\(streak) gün")
                    Spacer()
                    fact("Toplam", totalCount.formatted(.number.locale(appLocale)))
                }
                VStack(alignment: .leading, spacing: 6) {
                    fact("Seri", "\(streak) gün")
                    fact("Toplam", totalCount.formatted(.number.locale(appLocale)))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(16)
        .card()
    }

    private func fact(_ title: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(palette.muted)
            Text(value)
                .font(.serif(.headline, .semibold))
                .foregroundStyle(palette.ink)
                .monospacedDigit()
        }
        .fixedSize()
        .accessibilityElement(children: .combine)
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
                    .foregroundStyle(palette.wash)
                    .cornerRadius(6)
                }
                RuleMark(y: .value("Hedef", dailyGoal))
                    .foregroundStyle(palette.accent)
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .day)) { _ in
                    AxisValueLabel(format: .dateTime.weekday(.abbreviated).locale(appLocale), centered: true)
                        .foregroundStyle(palette.muted)
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading) { _ in
                    AxisGridLine().foregroundStyle(palette.line)
                    AxisValueLabel().foregroundStyle(palette.muted)
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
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
                Text(record.date.formatted(.dateTime.hour().minute().locale(appLocale)) + (record.isManual ? ", elle eklendi" : ""))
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
            Text(record.count.formatted(.number.locale(appLocale)))
                .font(.serif(.title3, .semibold))
                .foregroundStyle(palette.primary)
                .monospacedDigit()
        }
        .listRowBackground(palette.surface)
    }

    // MARK: - Yardımcılar

    private var isGoalDeletePresented: Binding<Bool> {
        Binding { goalToDelete != nil } set: { if !$0 { goalToDelete = nil } }
    }

    private func countedToday(_ dhikrKey: String) -> Int {
        dhikrDays.first { $0.dayKey == today && $0.dhikrKey == dhikrKey }?.count ?? 0
    }

    private func dayLabel(_ day: Int) -> String {
        if day == today { return "Bugün" }
        if day == AppDay.shift(today, by: -1) { return "Dün" }
        return AppDay.date(day).formatted(.dateTime.day().month(.wide).weekday(.wide).locale(appLocale))
    }

    private func delete(from group: DayGroup, at offsets: IndexSet) {
        for index in offsets {
            let record = group.records[index]
            // Elle yazılan sayı yanlışsa günün toplamından ve hedeften de düşsün.
            if record.isManual {
                if record.dhikrKey.isEmpty {
                    DailyStats.add(-record.count, on: record.day, in: modelContext)
                } else {
                    DailyStats.add(-record.count, for: record.dhikrKey, on: record.day, in: modelContext)
                }
                LongGoals.withdraw(record, in: modelContext)
            }
            modelContext.delete(record)
        }
    }

    private func clearRecords() {
        for record in records { modelContext.delete(record) }
        try? modelContext.save()
    }
}

#Preview {
    HistoryView()
        .modelContainer(for: [DhikrRecord.self, DailyStat.self, DhikrDay.self, LongGoal.self], inMemory: true)
}
