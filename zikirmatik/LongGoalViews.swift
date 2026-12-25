import SwiftUI
import SwiftData

struct LongGoalRow: View {
    @Environment(\.palette) private var palette
    let goal: LongGoal
    let today: Int
    /// Bu zikirden bugün çekilen.
    var countedToday = 0

    private func number(_ value: Int) -> String { value.formatted(.number.locale(appLocale)) }

    private var note: String {
        if goal.remaining == 0 { return "Hedef tamamlandı" }
        guard let need = goal.dailyNeed(today: today, countedToday: countedToday) else {
            return "Süre doldu, \(number(goal.remaining)) kaldı"
        }
        let days = goal.daysLeft(today: today)
        return days == 1 ? "Son gün, \(number(goal.remaining)) kaldı" : "\(days) gün kaldı, günde \(number(need)) çekersen yetişir"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) {
                    name.lineLimit(1)
                    Spacer()
                    amount
                }
                VStack(alignment: .leading, spacing: 2) {
                    name
                    amount
                }
            }
            WashBar(value: Double(goal.done) / Double(max(goal.amount, 1)))
            Text(note)
                .font(.caption)
                .foregroundStyle(palette.muted)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(goal.name), \(number(goal.amount)) hedefin \(number(goal.done)) tanesi çekildi. \(note)")
        .listRowBackground(palette.surface)
    }

    private var name: some View {
        Text(goal.name)
            .font(.serif(.headline, .medium))
            .foregroundStyle(palette.ink)
    }

    private var amount: some View {
        Text("\(number(goal.done)) / \(number(goal.amount))")
            .font(.subheadline.monospacedDigit())
            .foregroundStyle(palette.muted)
            .fixedSize()
    }
}

struct LongGoalForm: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.palette) private var palette
    @Query(sort: \CustomDhikr.createdAt) private var customs: [CustomDhikr]

    let today: Int
    @State private var dhikrKey = "preset:salavat"
    @State private var amountText = "10000"
    @State private var daysText = "40"

    private var amount: Int? { Int(amountText).flatMap { (1...10_000_000).contains($0) ? $0 : nil } }
    private var days: Int? { Int(daysText).flatMap { (1...3650).contains($0) ? $0 : nil } }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Zikir", selection: $dhikrKey) {
                        ForEach(DhikrLibrary.presets + customs.map { DhikrLibrary.dhikr(for: $0) }) { dhikr in
                            Text(dhikr.name).tag(dhikr.id)
                        }
                    }
                    LabeledContent("Toplam") { numberField($amountText) }
                    LabeledContent("Kaç günde") { numberField($daysText) }
                } footer: {
                    if let amount, let days {
                        Text("Günde \(((amount + days - 1) / days).formatted(.number.locale(appLocale))) çekersen yetişir. Zikir sekmesinde bu zikirle çektiklerin ve elle eklediklerin sayılır; namaz tesbihatı sayılmaz.")
                    } else {
                        Text("Toplam ve gün için birer sayı yaz.")
                    }
                }
                .listRowBackground(palette.surface)
            }
            .scrollContentBackground(.hidden)
            .background(palette.background)
            .navigationTitle("Yeni hedef")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("İptal") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kaydet") { save() }
                        .disabled(amount == nil || days == nil)
                }
            }
        }
        .tint(palette.primary)
    }

    private func numberField(_ text: Binding<String>) -> some View {
        TextField("Sayı", text: text)
            .keyboardType(.numberPad)
            .multilineTextAlignment(.trailing)
    }

    private func save() {
        guard let amount, let days else { return }
        let dhikr = DhikrLibrary.resolve(dhikrKey, customs: customs)
        modelContext.insert(LongGoal(
            dhikrKey: dhikr.id, name: dhikr.name, amount: amount,
            startKey: today, endKey: AppDay.shift(today, by: days - 1)
        ))
        dismiss()
    }
}
