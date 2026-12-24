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
    @AppStorage("target") private var target = 0
    @AppStorage("isCountdown") private var isCountdown = false
    /// Seçili olmayan zikirlerin kaldığı yer.
    @AppStorage(DhikrProgress.storageKey) private var progressData = Data()

    @State private var todayStat: DailyStat?
    /// Son tamamlanan turun kaydı; tur geri alınırsa Geçmiş'ten silinir.
    @State private var lastRecord: DhikrRecord?
    @State private var isPickerPresented = false
    @State private var isTargetPromptPresented = false
    @State private var targetInput = ""
    @State private var isResetPresented = false
    @ScaledMetric(relativeTo: .largeTitle) private var counterSize: CGFloat = 84
    @ScaledMetric(relativeTo: .title) private var arabicSize: CGFloat = 38

    private let targetPresets = [33, 99, 100, 500, 1000]

    /// Sınırsız modda halka 33'lük turlar hâlinde dolar, sayı ise durmadan artar.
    private let infiniteRingBeads = 33

    private var dhikr: Dhikr { DhikrLibrary.resolve(selectedKey, customs: customs) }
    private var isInfinite: Bool { target <= 0 }
    private var displayed: Int { (isCountdown && !isInfinite) ? max(target - count, 0) : count }
    private var ringTotal: Int { isInfinite ? infiniteRingBeads : target }
    private var ringFilled: Int {
        guard isInfinite else { return count }
        return count == 0 ? 0 : ((count - 1) % infiniteRingBeads) + 1
    }
    /// Kayıtlı ilerlemeler, seçili zikrin o anki durumuyla birlikte.
    private var allProgress: [String: DhikrProgress] {
        var all = DhikrProgress.decode(progressData)
        // Dolmuş tur zaten kaydedildi; dönüşte yeni turdan başlanır.
        let isRoundFull = !isInfinite && count >= target
        all[selectedKey] = DhikrProgress(count: isRoundFull ? 0 : count, rounds: rounds, target: target)
        return all
    }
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
                    if !isInfinite {
                        Text("\(target)")
                            .monospacedDigit()
                    }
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
            BeadRing(total: ringTotal, filled: ringFilled)
                .padding(22)

            GeometryReader { geo in
                VStack(spacing: 2) {
                    Text("\(displayed)")
                        .font(.serifSize(min(counterSize, geo.size.width * 0.3), .bold))
                        .foregroundStyle(palette.ink)
                        .monospacedDigit()
                        .contentTransition(.numericText(countsDown: isCountdown && !isInfinite))
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                    Text(isInfinite ? "sınırsız" : (isCountdown ? "kaldı" : "/ \(target)"))
                        .font(.serif(.footnote, .regular))
                        .foregroundStyle(palette.muted)
                        .monospacedDigit()
                }
                .padding(.horizontal, 66)
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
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
                Text(isInfinite ? "Serbest" : "Tur \(rounds)")
                    .font(.serif(.subheadline))
                    .foregroundStyle(palette.ink)
                Text("Bugün \(todayCount)")
                    .font(.caption)
                    .foregroundStyle(palette.muted)
            }
            .monospacedDigit()

            Spacer()

            Menu {
                if !isInfinite {
                    Button {
                        isCountdown.toggle()
                    } label: {
                        Label(isCountdown ? "İleri say" : "Geri say", systemImage: isCountdown ? "arrow.up" : "arrow.down")
                    }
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
        if !isInfinite && count >= target {
            count = 0
        }
        withAnimation(.snappy(duration: 0.2)) {
            count += 1
        }
        bumpToday(1)
        if !isInfinite && count >= target {
            completeRound()
        } else if isInfinite && count % infiniteRingBeads == 0 {
            Feedback.complete()
        } else {
            Feedback.tap()
        }
    }

    /// Sınırsız modda biriken sayıyı Geçmiş'e yazar (sıfırlarken ya da sayının altında bir hedef seçilince).
    private func saveInfiniteSession() {
        guard isInfinite, count > 0 else { return }
        modelContext.insert(DhikrRecord(name: dhikr.name, arabic: dhikr.arabic, count: count))
    }

    private func completeRound() {
        Feedback.complete()
        rounds += 1
        let record = DhikrRecord(name: dhikr.name, arabic: dhikr.arabic, count: target)
        modelContext.insert(record)
        lastRecord = record
        // Dolu halka kısa süre görünsün, sonra yeni tura sıfırlansın.
        let finishedKey = selectedKey
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            // Bu arada başka zikre geçildiyse onun sayısına dokunma.
            if selectedKey == finishedKey && !isInfinite && count >= target {
                withAnimation(.snappy(duration: 0.3)) {
                    count = 0
                }
            }
        }
    }

    private func undo() {
        guard count > 0 else { return }
        if !isInfinite, count >= target, let record = lastRecord {
            // Dolan tur geri alınıyor; yeniden dolunca ikinci kez yazılmasın.
            modelContext.delete(record)
            lastRecord = nil
            rounds = max(0, rounds - 1)
        }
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
        if new.target > 0 && saved.count >= new.target {
            saveInfinite(saved, of: old)
            saved.count = 0
        }
        saved.target = new.target
        all[new.id] = saved
        progressData = DhikrProgress.encode(all)
    }

    /// Silinen zikrin kaldığı yeri de siler; seçiliyse varsayılan zikre döner.
    private func forget(_ dhikr: Dhikr) {
        var all = allProgress
        if let saved = all.removeValue(forKey: dhikr.id) {
            saveInfinite(saved, of: dhikr)
        }
        progressData = DhikrProgress.encode(all)
        if dhikr.id == selectedKey {
            let fallback = DhikrLibrary.resolve(DhikrLibrary.defaultKey, customs: [])
            open(fallback, from: all[fallback.id])
        }
    }

    private func saveInfinite(_ saved: DhikrProgress, of dhikr: Dhikr) {
        guard saved.target <= 0, saved.count > 0 else { return }
        modelContext.insert(DhikrRecord(name: dhikr.name, arabic: dhikr.arabic, count: saved.count))
    }

    private func setTarget(_ value: Int) {
        guard value != target else { return }
        if value > 0 && count >= value {
            // Yeni hedef mevcut sayının altında kaldı; birikeni kaydet, sıfırla.
            saveInfiniteSession()
            count = 0
        }
        target = value
    }

    private func reset() {
        saveInfiniteSession()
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
