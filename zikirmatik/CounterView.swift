import SwiftUI
import SwiftData

struct CounterView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.palette) private var palette
    @Query(sort: \CustomDhikr.createdAt) private var customs: [CustomDhikr]
    @Query(sort: \DailyStat.day, order: .reverse) private var stats: [DailyStat]

    @AppStorage("count") private var count = 0
    @AppStorage("completedRounds") private var rounds = 0
    @AppStorage("selectedDhikrKey") private var selectedKey = DhikrLibrary.defaultKey
    @AppStorage("target") private var target = 33
    @AppStorage("isCountdown") private var isCountdown = false

    @State private var todayStat: DailyStat?
    @State private var isPickerPresented = false
    @State private var isTargetPromptPresented = false
    @State private var targetInput = ""
    @State private var isResetPresented = false
    @ScaledMetric(relativeTo: .largeTitle) private var counterSize: CGFloat = 84
    @ScaledMetric(relativeTo: .title) private var arabicSize: CGFloat = 38

    private let targetPresets = [33, 99, 100, 500, 1000]

    private var dhikr: Dhikr { DhikrLibrary.resolve(selectedKey, customs: customs) }
    private var displayed: Int { isCountdown ? max(target - count, 0) : count }
    private var todayCount: Int {
        guard let first = stats.first, Calendar.current.isDateInToday(first.day) else { return 0 }
        return first.count
    }

    var body: some View {
        ZStack {
            palette.background.ignoresSafeArea()
            PatternBackground()

            VStack(spacing: 0) {
                header
                    .padding(.horizontal, 20)
                    .padding(.top, 8)

                title
                    .padding(.top, 24)
                    .padding(.horizontal, 28)

                tapArea

                controls
                    .padding(.horizontal, 20)
                    .padding(.bottom, 10)
            }
        }
        .sheet(isPresented: $isPickerPresented) {
            DhikrPickerView(selectedKey: selectedKey) { chosen in
                select(chosen)
            }
        }
        .alert("Özel hedef", isPresented: $isTargetPromptPresented) {
            TextField("Sayı", text: $targetInput)
                .keyboardType(.numberPad)
            Button("Tamam") {
                if let value = Int(targetInput), value > 0 {
                    setTarget(value)
                }
            }
            Button("İptal", role: .cancel) {}
        }
        .confirmationDialog("Sayaç ve tur sayısı sıfırlansın mı?", isPresented: $isResetPresented, titleVisibility: .visible) {
            Button("Sıfırla", role: .destructive) { reset() }
            Button("Vazgeç", role: .cancel) {}
        }
        .onAppear { Feedback.prepare() }
    }

    // MARK: - Parçalar

    private var header: some View {
        HStack {
            Button {
                isPickerPresented = true
            } label: {
                HStack(spacing: 6) {
                    Text(dhikr.name)
                        .lineLimit(1)
                    Image(systemName: "chevron.down")
                        .font(.caption2.weight(.semibold))
                }
            }
            .buttonStyle(PillButtonStyle())
            .accessibilityLabel("Zikir seç, seçili: \(dhikr.name)")

            Spacer()

            Menu {
                ForEach(targetPresets, id: \.self) { preset in
                    Button {
                        setTarget(preset)
                    } label: {
                        if preset == target {
                            Label("\(preset)", systemImage: "checkmark")
                        } else {
                            Text("\(preset)")
                        }
                    }
                }
                Button("Özel…") {
                    targetInput = "\(target)"
                    isTargetPromptPresented = true
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "scope")
                    Text("\(target)")
                        .monospacedDigit()
                }
            }
            .buttonStyle(PillButtonStyle())
            .accessibilityLabel("Hedef \(target)")
        }
    }

    private var title: some View {
        VStack(spacing: 10) {
            if dhikr.arabic.isEmpty {
                Text(dhikr.name)
                    .font(.serif(.title, .semibold))
                    .foregroundStyle(palette.ink)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
            } else {
                Text(dhikr.arabic)
                    .font(.arabic(arabicSize))
                    .foregroundStyle(palette.ink)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
            }

            OrnamentDivider()

            if !dhikr.meaning.isEmpty {
                Text(dhikr.meaning)
                    .font(.serif(.subheadline, .regular))
                    .italic()
                    .foregroundStyle(palette.muted)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
        }
    }

    private var tapArea: some View {
        ZStack {
            BeadRing(total: target, filled: count)
                .padding(22)

            VStack(spacing: 2) {
                Text("\(displayed)")
                    .font(.serifSize(counterSize, .bold))
                    .foregroundStyle(palette.ink)
                    .monospacedDigit()
                    .contentTransition(.numericText(countsDown: isCountdown))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                Text(isCountdown ? "kaldı" : "/ \(target)")
                    .font(.serif(.footnote, .regular))
                    .foregroundStyle(palette.muted)
                    .monospacedDigit()
            }
            .padding(.horizontal, 56)
        }
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: 380)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture { handleTap() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Zikir çek")
        .accessibilityValue("\(displayed)")
        .accessibilityAddTraits(.isButton)
    }

    private var controls: some View {
        HStack {
            Button {
                undo()
            } label: {
                Label("Geri al", systemImage: "arrow.uturn.backward")
            }
            .buttonStyle(PillButtonStyle())
            .disabled(count == 0)

            Spacer()

            VStack(spacing: 2) {
                Text("Tur \(rounds)")
                    .font(.serif(.subheadline))
                    .foregroundStyle(palette.ink)
                Text("Bugün \(todayCount)")
                    .font(.caption)
                    .foregroundStyle(palette.muted)
            }
            .monospacedDigit()

            Spacer()

            Menu {
                Button {
                    isCountdown.toggle()
                } label: {
                    Label(isCountdown ? "İleri say" : "Geri say", systemImage: isCountdown ? "arrow.up" : "arrow.down")
                }
                Button(role: .destructive) {
                    isResetPresented = true
                } label: {
                    Label("Sıfırla", systemImage: "arrow.counterclockwise")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .frame(width: 20)
            }
            .buttonStyle(PillButtonStyle())
            .accessibilityLabel("Diğer seçenekler")
        }
    }

    // MARK: - İşlemler

    private func handleTap() {
        // Önceki tur ekranda dolu hâlde bekliyorsa yeni tura geç.
        if count >= target {
            count = 0
        }
        withAnimation(.snappy(duration: 0.2)) {
            count += 1
        }
        bumpToday(1)
        if count >= target {
            completeRound()
        } else {
            Feedback.tap()
        }
    }

    private func completeRound() {
        Feedback.complete()
        rounds += 1
        modelContext.insert(DhikrRecord(name: dhikr.name, arabic: dhikr.arabic, count: target))
        // Dolu halka kısa süre görünsün, sonra yeni tura sıfırlansın.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            if count >= target {
                withAnimation(.snappy(duration: 0.3)) {
                    count = 0
                }
            }
        }
    }

    private func undo() {
        guard count > 0 else { return }
        withAnimation(.snappy(duration: 0.2)) {
            count -= 1
        }
        bumpToday(-1)
        Feedback.tap()
    }

    private func bumpToday(_ delta: Int) {
        let stat = DailyStats.today(reusing: todayStat, in: modelContext)
        todayStat = stat
        stat.count = max(0, stat.count + delta)
    }

    private func select(_ chosen: Dhikr) {
        selectedKey = chosen.id
        target = chosen.target
        count = 0
        rounds = 0
    }

    private func setTarget(_ value: Int) {
        target = value
        if count >= value {
            count = 0
        }
    }

    private func reset() {
        withAnimation(.snappy(duration: 0.3)) {
            count = 0
        }
        rounds = 0
    }
}

#Preview {
    CounterView()
        .modelContainer(for: [DhikrRecord.self, CustomDhikr.self, DailyStat.self], inMemory: true)
}
