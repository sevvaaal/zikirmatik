import SwiftUI
import SwiftData
import Charts

struct HistoryView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \DhikrRecord.date, order: .reverse) private var records: [DhikrRecord]
    @State private var isClearAllConfirmationPresented = false

    private var last7DaysData: [(day: Date, total: Int)] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let days = (0..<7).reversed().map { calendar.date(byAdding: .day, value: -$0, to: today)! }
        return days.map { day in
            let total = records
                .filter { calendar.isDate($0.date, inSameDayAs: day) }
                .reduce(0) { $0 + $1.count }
            return (day, total)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Son 7 gün") {
                    Chart(last7DaysData, id: \.day) { item in
                        BarMark(
                            x: .value("Gün", item.day, unit: .day),
                            y: .value("Zikir", item.total)
                        )
                    }
                    .frame(height: 160)
                    .padding(.vertical, 8)
                }

                Section("Geçmiş") {
                    if records.isEmpty {
                        Text("Henüz kayıt yok")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(records) { record in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(record.name)
                                    .font(.headline)
                                HStack {
                                    Text("\(record.count) kez")
                                    Spacer()
                                    Text(record.date.formatted(date: .abbreviated, time: .shortened))
                                }
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            }
                        }
                        .onDelete(perform: deleteRecords)
                    }
                }
            }
            .navigationTitle("Geçmiş")
            .toolbar {
                if !records.isEmpty {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button("Tümünü sil", role: .destructive) {
                            isClearAllConfirmationPresented = true
                        }
                    }
                }
            }
            .alert("Tüm geçmiş silinsin mi?", isPresented: $isClearAllConfirmationPresented) {
                Button("Sil", role: .destructive) {
                    clearAll()
                }
                Button("İptal", role: .cancel) {}
            }
        }
    }

    private func deleteRecords(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(records[index])
        }
    }

    private func clearAll() {
        for record in records {
            modelContext.delete(record)
        }
    }
}

#Preview {
    HistoryView()
        .modelContainer(for: DhikrRecord.self, inMemory: true)
}
