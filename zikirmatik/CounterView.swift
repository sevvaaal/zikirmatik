import SwiftUI
import SwiftData

struct CounterView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.palette) private var palette
    @Environment(\.today) private var today
    @Query(sort: \CustomDhikr.createdAt) private var customs: [CustomDhikr]
    @Query(sort: \DailyStat.dayKey, order: .reverse) private var stats: [DailyStat]
    @Query private var goals: [LongGoal]

    @AppStorage("count") private var count = 0
    @AppStorage("completedRounds") private var rounds = 0
    @AppStorage("selectedDhikrKey") private var selectedKey = DhikrLibrary.defaultKey
    @AppStorage("target") private var target = 0
    @AppStorage("isCountdown") private var isCountdown = false
    /// Seçili olmayan zikirlerin kaldığı yer.
    @AppStorage(DhikrProgress.storageKey) private var progressData = Data()

    /// Son tamamlanan turun kaydı; tur geri alınırsa Geçmiş'ten silinir.
    @State private var lastRecord: DhikrRecord?
    @State private var isPickerPresented = false
    @State private var isTargetPromptPresented = false
    @State private var targetInput = ""
    @State private var isResetPresented = false
    @State private var isManualPresented = false
    @State private var manualInput = ""
    @State private var isManualInvalid = false
    @State private var isQuiet = false
    @ScaledMetric(relativeTo: .largeTitle) private var counterSize: CGFloat = 84
    @ScaledMetric(relativeTo: .title) private var arabicSize: CGFloat = 38

    private let targetPresets = [33, 99, 100, 500, 1000]

    private var dhikr: Dhikr { DhikrLibrary.resolve(selectedKey, customs: customs) }
    /// Seçili zikrin sayacı; kuralları Counting.swift'te.
    private var session: DhikrProgress {
        get { DhikrProgress(count: count, rounds: rounds, target: target) }
        nonmutating set {
            count = newValue.count
            rounds = newValue.rounds
            target = newValue.target
        }
    }
    private var isInfinite: Bool { session.isInfinite }
    private var displayed: Int { (isCountdown && !isInfinite) ? max(target - count, 0) : count }
    private var ringTotal: Int { isInfinite ? DhikrProgress.infiniteRingBeads : target }
    private var ringFilled: Int {
        guard isInfinite else { return count }
        return count == 0 ? 0 : ((count - 1) % DhikrProgress.infiniteRingBeads) + 1
    }
    /// Kayıtlı ilerlemeler, seçili zikrin o anki durumuyla birlikte.
    private var allProgress: [String: DhikrProgress] {
        var all = DhikrProgress.decode(progressData)
        // Dolmuş tur zaten kaydedildi; dönüşte yeni turdan başlanır.
        var current = session
        current.finishRound()
        all[selectedKey] = current
        return all
    }
    /// Henüz hiç zikir çekilmediyse halkanın ortasında ne yapılacağı yazar.
    private var isFirstUse: Bool { count == 0 && rounds == 0 && stats.allSatisfy { $0.count == 0 } }
    private var longGoal: LongGoal? { LongGoals.current(for: dhikr.id, in: goals, today: today) }
    private var todayCount: Int { DailyStats.count(on: today, in: stats) }

    var body: some View {
        ZStack {
            SkyBackground()

            VStack(spacing: 0) {
                header
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)

                title
                    .padding(.top, 24)
                    .padding(.horizontal, 28)
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .layoutPriority(1)

                tapArea
                    .zIndex(-1) // ışık yazıların üstüne taşmasın

                if let longGoal {
                    longGoalNote(longGoal)
                        .padding(.horizontal, 28)
                        .padding(.bottom, 10)
                        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                }

                controls
                    .padding(.horizontal, 20)
                    .padding(.bottom, 10)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            }
        }
        .sheet(isPresented: $isPickerPresented) {
            DhikrPickerView(
                selectedKey: selectedKey,
                progress: allProgress,
                onSelect: select,
                onEdit: applyEdit,
                onDelete: forget
            )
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
        .alert("Elle ekle", isPresented: $isManualPresented) {
            TextField("Sayı", text: $manualInput)
                .keyboardType(.numberPad)
            Button("Ekle") {
                if let value = Int(manualInput), (1...100_000).contains(value) {
                    addManually(value)
                } else {
                    isManualInvalid = true
                }
            }
            Button("İptal", role: .cancel) {}
        } message: {
            Text("Başka yerde çektiğin \(dhikr.name) sayısını yaz. Bugüne ve Geçmiş'e eklenir, sayaç değişmez.")
        }
        .alert("Eklenmedi", isPresented: $isManualInvalid) {
            Button("Tamam", role: .cancel) {}
        } message: {
            Text("1 ile 100.000 arasında bir sayı yaz.")
        }
        .fullScreenCover(isPresented: $isQuiet) {
            QuietModeView(title: dhikr.name, count: displayed, target: target, isCountdown: isCountdown && !isInfinite, onTap: handleTap, onUndo: undo)
        }
        .confirmationDialog(isInfinite ? "Sayaç sıfırlansın mı? Çekilen \(count) zikir Geçmiş'e kaydedilir." : "Sayaç ve tur sayısı sıfırlansın mı?", isPresented: $isResetPresented, titleVisibility: .visible) {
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

            QuietModeButton(isPresented: $isQuiet)

            Menu {
                Button {
                    setTarget(0)
                } label: {
                    if isInfinite {
                        Label("Sınırsız", systemImage: "checkmark")
                    } else {
                        Label("Sınırsız", systemImage: "infinity")
                    }
                }
                Divider()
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
                    targetInput = isInfinite ? "33" : "\(target)"
                    isTargetPromptPresented = true
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: isInfinite ? "infinity" : "scope")
                    Text(isInfinite ? "Hedef" : "\(target)")
                        .monospacedDigit()
                }
            }
            .buttonStyle(PillButtonStyle())
            .accessibilityLabel(isInfinite ? "Hedef sınırsız" : "Hedef \(target)")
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
                    .font(.arabic(min(arabicSize, 46)))
                    .foregroundStyle(palette.ink)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
                if let reading = dhikr.reading {
                    Text(reading)
                        .font(.serif(.title3, .semibold))
                        .foregroundStyle(palette.primary)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                }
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
            BeadRing(total: ringTotal, filled: ringFilled)
                .padding(BeadRing.outerPadding)

            GeometryReader { geo in
                VStack(spacing: 2) {
                    Text("\(displayed)")
                        .font(.serifSize(min(counterSize, geo.size.width * 0.3), .bold))
                        .foregroundStyle(palette.ink)
                        .monospacedDigit()
                        .contentTransition(.numericText(countsDown: isCountdown && !isInfinite))
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                    Text(isFirstUse ? "Saymak için dokun" : isInfinite ? "sınırsız" : (isCountdown ? "kaldı" : "/ \(target)"))
                        .font(.serif(.footnote, .regular))
                        .foregroundStyle(palette.muted)
                        .monospacedDigit()
                }
                .padding(.horizontal, BeadRing.numberInset(side: geo.size.width))
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: 380)
        .frame(maxWidth: .infinity, minHeight: 92, maxHeight: .infinity) // çok büyük yazıda sayı kaybolmasın
        .contentShape(Rectangle())
        .onTapGesture { handleTap() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Zikir çek")
        .accessibilityValue(isInfinite ? "\(count), sınırsız" : (isCountdown ? "\(displayed) kaldı, hedef \(target)" : "\(count), hedef \(target)"))
        .accessibilityAddTraits(.isButton)
    }

    /// Seçili zikre konmuş uzun vadeli hedefin durumu.
    private func longGoalNote(_ goal: LongGoal) -> some View {
        let done = goal.done.formatted(.number.locale(appLocale))
        let amount = goal.amount.formatted(.number.locale(appLocale))
        return Text("Uzun hedef \(done) / \(amount)")
            .font(.subheadline.monospacedDigit())
            .foregroundStyle(palette.muted)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .accessibilityLabel("Uzun vadeli hedef, \(amount) zikrin \(done) tanesi çekildi")
    }

    private var controls: some View {
        // Yan sütunlar eşit genişlikte; ortadaki, düğmeler farklı boyda olsa da tam ortada kalır.
        HStack {
            Button {
                undo()
            } label: {
                // Çok büyük yazıda sığmazsa kesilmesin, yalnız simge kalsın.
                if dynamicTypeSize.isAccessibilitySize {
                    Image(systemName: "arrow.uturn.backward")
                } else {
                    Label("Geri al", systemImage: "arrow.uturn.backward")
                }
            }
            .buttonStyle(PillButtonStyle())
            .accessibilityLabel("Geri al")
            .disabled(count == 0)
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(spacing: 2) {
                Text(isInfinite ? "Serbest" : "\(rounds) tur")
                    .font(.serif(.subheadline))
                    .foregroundStyle(palette.ink)
                Text("Bugün \(todayCount)")
                    .font(.caption)
                    .foregroundStyle(palette.muted)
            }
            .monospacedDigit()
            .layoutPriority(1)

            Menu {
                if !isInfinite {
                    Button {
                        isCountdown.toggle()
                    } label: {
                        Label(isCountdown ? "İleri say" : "Geri say", systemImage: isCountdown ? "arrow.up" : "arrow.down")
                    }
                }
                Button {
                    manualInput = ""
                    isManualPresented = true
                } label: {
                    Label("Elle ekle…", systemImage: "plus")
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
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    // MARK: - İşlemler

    private func handleTap() {
        var next = session
        let result = next.tap()
        withAnimation(.snappy(duration: 0.2)) { session = next }
        tally(1)
        switch result {
        case .roundCompleted:
            Feedback.complete()
            lastRecord = saveRecord(target, of: dhikr)
            closeRoundAfterDelay()
        case .ringCompleted:
            Feedback.complete()
        case .counted, .ignored:
            Feedback.tap()
        }
    }

    /// Günün toplamına ve bu zikre konmuş uzun vadeli hedeflere yazar.
    private func tally(_ delta: Int) {
        DailyStats.add(delta, for: dhikr.id, in: modelContext)
        LongGoals.add(delta, for: dhikr.id, in: modelContext)
    }

    private func addManually(_ amount: Int) {
        saveRecord(amount, of: dhikr)?.isManual = true
        tally(amount)
        Feedback.complete()
    }

    /// Dolu halka kısa süre görünsün, sonra yeni tura sıfırlansın.
    private func closeRoundAfterDelay() {
        let finishedKey = selectedKey
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            // Bu arada başka zikre geçildiyse onun sayısına dokunma.
            guard selectedKey == finishedKey else { return }
            withAnimation(.snappy(duration: 0.3)) { session.finishRound() }
        }
    }

    @discardableResult
    private func saveRecord(_ amount: Int, of dhikr: Dhikr) -> DhikrRecord? {
        guard amount > 0 else { return nil }
        let record = DhikrRecord(name: dhikr.name, arabic: dhikr.arabic, count: amount, dhikrKey: dhikr.id)
        modelContext.insert(record)
        return record
    }

    private func undo() {
        guard count > 0 else { return }
        var next = session
        if next.undo(), let record = lastRecord {
            // Dolan tur geri alınıyor; yeniden dolunca ikinci kez yazılmasın.
            modelContext.delete(record)
            lastRecord = nil
        }
        withAnimation(.snappy(duration: 0.2)) { session = next }
        DailyStats.undo(for: dhikr.id, in: modelContext)
        LongGoals.add(-1, for: dhikr.id, in: modelContext)
        Feedback.tap()
    }

    private func select(_ chosen: Dhikr) {
        guard chosen.id != selectedKey else { return }
        let all = allProgress
        progressData = DhikrProgress.encode(all)
        open(chosen, from: all[chosen.id])
    }

    private func open(_ dhikr: Dhikr, from saved: DhikrProgress?) {
        selectedKey = dhikr.id
        target = saved?.target ?? dhikr.target
        count = saved?.count ?? 0
        rounds = saved?.rounds ?? 0
        lastRecord = nil
    }

    /// Düzenlenen zikrin hedefi değiştiyse kalınan yeri yeni hedefe uydurur.
    private func applyEdit(from old: Dhikr, to new: Dhikr) {
        guard old.target != new.target else { return }
        if new.id == selectedKey {
            setTarget(new.target)
            return
        }
        var all = DhikrProgress.decode(progressData)
        guard var saved = all[new.id] else { return }
        saveRecord(saved.setTarget(new.target), of: old)
        all[new.id] = saved
        progressData = DhikrProgress.encode(all)
    }

    /// Silinen zikrin kaldığı yeri de siler; seçiliyse varsayılan zikre döner.
    private func forget(_ dhikr: Dhikr) {
        var all = allProgress
        if var saved = all.removeValue(forKey: dhikr.id) {
            saveRecord(saved.reset(), of: dhikr)
        }
        progressData = DhikrProgress.encode(all)
        if dhikr.id == selectedKey {
            let fallback = DhikrLibrary.resolve(DhikrLibrary.defaultKey, customs: [])
            open(fallback, from: all[fallback.id])
        }
    }

    private func setTarget(_ value: Int) {
        guard value != target else { return }
        saveRecord(session.setTarget(value), of: dhikr)
    }

    private func reset() {
        var next = session
        saveRecord(next.reset(), of: dhikr)
        withAnimation(.snappy(duration: 0.3)) { session = next }
    }
}

#Preview {
    CounterView()
        .modelContainer(for: [DhikrRecord.self, CustomDhikr.self, DailyStat.self, DhikrDay.self, LongGoal.self], inMemory: true)
}
