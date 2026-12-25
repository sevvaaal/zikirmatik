import SwiftUI
import SwiftData

struct EsmaulHusnaView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.palette) private var palette

    @AppStorage("esmaIndex") private var index = 0
    @AppStorage("esmaCount") private var esmaCount = 0
    @AppStorage(EsmaSession.storageKey) private var savedData = Data()

    /// Son tamamlanan turun kaydı; tur geri alınırsa Geçmiş'ten silinir.
    @State private var lastRecord: DhikrRecord?
    @State private var isListPresented = false
    @State private var isQuiet = false
    @ScaledMetric(relativeTo: .largeTitle) private var counterSize: CGFloat = 76
    @ScaledMetric(relativeTo: .largeTitle) private var arabicSize: CGFloat = 52

    /// Seçili ismin sayacı ve diğer isimlerde yarım kalanlar; kuralları Counting.swift'te.
    private var session: EsmaSession {
        get {
            EsmaSession(
                index: min(max(index, 0), esmaulHusnaList.count - 1),
                count: esmaCount,
                saved: EsmaSession.decode(savedData)
            )
        }
        nonmutating set {
            index = newValue.index
            esmaCount = newValue.count
            savedData = EsmaSession.encode(newValue.saved)
        }
    }
    private var statKey: String { "esma:\(current.id)" }
    private var current: EsmaName { esmaulHusnaList[min(max(index, 0), esmaulHusnaList.count - 1)] }

    var body: some View {
        ZStack {
            SkyBackground()

            VStack(spacing: 0) {
                header
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)

                title
                    .padding(.top, 20)
                    .padding(.horizontal, 28)
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .layoutPriority(1)

                tapArea
                    .zIndex(-1) // ışık yazıların üstüne taşmasın

                controls
                    .padding(.horizontal, 20)
                    .padding(.bottom, 10)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            }
        }
        .sheet(isPresented: $isListPresented) {
            EsmaulHusnaListView(selectedIndex: index) { session.go(to: $0) }
        }
        .fullScreenCover(isPresented: $isQuiet) {
            QuietModeView(title: current.name, count: esmaCount, target: current.zikirSayisi, onTap: handleTap, onUndo: undo)
        }
        .onAppear { Feedback.prepare() }
    }

    // MARK: - Parçalar

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Esmâ-ül Hüsnâ")
                    .font(.serif(.title2, .semibold))
                    .foregroundStyle(palette.ink)
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
                Text("\(current.id) / \(esmaulHusnaList.count)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(palette.muted)
            }
            Spacer()
            QuietModeButton(isPresented: $isQuiet)
            Button {
                isListPresented = true
            } label: {
                Label("Liste", systemImage: "list.bullet")
            }
            .buttonStyle(PillButtonStyle())
        }
    }

    private var title: some View {
        VStack(spacing: 10) {
            Text(current.arabic)
                .font(.arabic(min(arabicSize, 64)))
                .foregroundStyle(palette.ink)
                .multilineTextAlignment(.center)
                .lineLimit(1)
                .minimumScaleFactor(0.5)

            Text(current.name)
                .font(.serif(.title2, .semibold))
                .foregroundStyle(palette.primary)

            OrnamentDivider()

            Text(current.meaning)
                .font(.serif(.subheadline, .regular))
                .italic()
                .foregroundStyle(palette.muted)
                .multilineTextAlignment(.center)
                .lineLimit(2)
        }
    }

    private var tapArea: some View {
        ZStack {
            BeadRing(total: current.zikirSayisi, filled: esmaCount)
                .padding(BeadRing.outerPadding)

            GeometryReader { geo in
                VStack(spacing: 2) {
                    Text("\(esmaCount)")
                        .font(.serifSize(min(counterSize, geo.size.width * 0.3), .bold))
                        .foregroundStyle(palette.ink)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                    Text("/ \(current.zikirSayisi)")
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
        .accessibilityLabel("\(current.name) çek")
        .accessibilityValue("\(esmaCount), hedef \(current.zikirSayisi)")
        .accessibilityAddTraits(.isButton)
    }

    private var controls: some View {
        // Yan sütunlar eşit genişlikte; ortadaki, düğmeler farklı boyda olsa da tam ortada kalır.
        HStack {
            Button {
                goToPrevious()
            } label: {
                AdaptiveLabel(title: "Önceki", systemImage: "chevron.left")
            }
            .buttonStyle(PillButtonStyle())
            .accessibilityLabel("Önceki isim")
            .disabled(index == 0)
            .frame(maxWidth: .infinity, alignment: .leading)

            Button {
                undo()
            } label: {
                Image(systemName: "arrow.uturn.backward")
                    .frame(width: 20)
            }
            .buttonStyle(PillButtonStyle())
            .disabled(esmaCount == 0)
            .accessibilityLabel("Geri al")
            .layoutPriority(1)

            Button {
                goToNext()
            } label: {
                AdaptiveLabel(title: "Sonraki", systemImage: "chevron.right", isIconTrailing: true)
            }
            .buttonStyle(PillButtonStyle())
            .accessibilityLabel("Sonraki isim")
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    // MARK: - İşlemler

    private func handleTap() {
        var next = session
        let result = next.tap()
        withAnimation(.snappy(duration: 0.2)) { session = next }
        DailyStats.add(1, for: statKey, in: modelContext)
        guard result == .roundCompleted else {
            Feedback.tap()
            return
        }
        Feedback.complete()
        let record = DhikrRecord(name: current.name, arabic: current.arabic, count: current.zikirSayisi, dhikrKey: statKey)
        modelContext.insert(record)
        lastRecord = record
        let finishedIndex = index
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            guard index == finishedIndex else { return }
            withAnimation(.snappy(duration: 0.3)) { session.finishName() }
        }
    }

    private func undo() {
        guard esmaCount > 0 else { return }
        var next = session
        if next.undo(), let record = lastRecord {
            // Dolan tur geri alınıyor; yeniden dolunca ikinci kez yazılmasın.
            modelContext.delete(record)
            lastRecord = nil
        }
        withAnimation(.snappy(duration: 0.2)) { session = next }
        DailyStats.undo(for: statKey, in: modelContext)
        Feedback.tap()
    }

    private func goToNext() {
        withAnimation(.snappy(duration: 0.3)) { session.next() }
    }

    private func goToPrevious() {
        withAnimation(.snappy(duration: 0.3)) { session.previous() }
    }
}

struct EsmaulHusnaListView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var palette
    let selectedIndex: Int
    let onSelect: (Int) -> Void
    @State private var searchText = ""

    private var filtered: [EsmaName] {
        let query = searchText.trimmingCharacters(in: .whitespaces).searchFolded
        guard !query.isEmpty else { return esmaulHusnaList }
        return esmaulHusnaList.filter {
            $0.name.searchFolded.contains(query) || $0.meaning.searchFolded.contains(query)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(filtered) { esma in
                        row(esma)
                    }
                } footer: {
                    if !filtered.isEmpty {
                        Text("Sayılar, isimlerin ebced değerine dayanan geleneksel sayılardır. Dinî bir zorunluluk değildir, dilediğin kadar çekebilirsin.")
                            .foregroundStyle(palette.muted)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(palette.background)
            .overlay {
                if filtered.isEmpty {
                    ContentUnavailableView("Sonuç yok", systemImage: "magnifyingglass", description: Text("Farklı bir isim ya da anlam dene."))
                }
            }
            .searchable(text: $searchText, prompt: "İsim veya anlam ara")
            .navigationTitle("99 İsim")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Kapat") { dismiss() }
                }
            }
        }
        .tint(palette.primary)
    }

    private func row(_ esma: EsmaName) -> some View {
        Button {
            onSelect(esma.id - 1)
            dismiss()
        } label: {
            HStack(spacing: 12) {
                Text("\(esma.id)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(palette.muted)
                    .frame(width: 26, alignment: .trailing)
                VStack(alignment: .leading, spacing: 3) {
                    Text(esma.name)
                        .font(.serif(.headline, .medium))
                        .foregroundStyle(palette.ink)
                    Text(esma.meaning)
                        .font(.caption)
                        .foregroundStyle(palette.muted)
                        .lineLimit(2)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 3) {
                    Text(esma.arabic)
                        .font(.arabic(20))
                        .foregroundStyle(palette.ink)
                    Text("\(esma.zikirSayisi)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(palette.muted)
                }
                if esma.id - 1 == selectedIndex {
                    Image(systemName: "checkmark")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(palette.accent)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .listRowBackground(palette.surface)
    }
}

#Preview {
    EsmaulHusnaView()
        .modelContainer(for: [DhikrRecord.self, DailyStat.self, DhikrDay.self, LongGoal.self], inMemory: true)
}
