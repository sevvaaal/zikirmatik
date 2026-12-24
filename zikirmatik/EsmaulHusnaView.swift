import SwiftUI
import SwiftData

struct EsmaulHusnaView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.palette) private var palette

    @AppStorage("esmaIndex") private var index = 0
    @AppStorage("esmaCount") private var esmaCount = 0

    @State private var todayStat: DailyStat?
    /// Son tamamlanan turun kaydı; tur geri alınırsa Geçmiş'ten silinir.
    @State private var lastRecord: DhikrRecord?
    @State private var isListPresented = false
    @ScaledMetric(relativeTo: .largeTitle) private var counterSize: CGFloat = 76
    @ScaledMetric(relativeTo: .largeTitle) private var arabicSize: CGFloat = 52

    private var current: EsmaName { esmaulHusnaList[min(max(index, 0), esmaulHusnaList.count - 1)] }

    var body: some View {
        ZStack {
            palette.background.ignoresSafeArea()
            PatternBackground()

            VStack(spacing: 0) {
                header
                    .padding(.horizontal, 20)
                    .padding(.top, 8)

                title
                    .padding(.top, 20)
                    .padding(.horizontal, 28)

                tapArea

                controls
                    .padding(.horizontal, 20)
                    .padding(.bottom, 10)
            }
        }
        .sheet(isPresented: $isListPresented) {
            EsmaulHusnaListView(selectedIndex: $index, esmaCount: $esmaCount)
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
                Text("\(current.id) / \(esmaulHusnaList.count)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(palette.muted)
            }
            Spacer()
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
                .font(.arabic(arabicSize))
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
                .padding(22)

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
                .padding(.horizontal, 56)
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
        .accessibilityLabel("\(current.name) çek")
        .accessibilityValue("\(esmaCount) / \(current.zikirSayisi)")
        .accessibilityAddTraits(.isButton)
    }

    private var controls: some View {
        HStack {
            Button {
                goToPrevious()
            } label: {
                Label("Önceki", systemImage: "chevron.left")
            }
            .buttonStyle(PillButtonStyle())
            .disabled(index == 0)

            Spacer()

            Button {
                undo()
            } label: {
                Image(systemName: "arrow.uturn.backward")
                    .frame(width: 20)
            }
            .buttonStyle(PillButtonStyle())
            .disabled(esmaCount == 0)
            .accessibilityLabel("Geri al")

            Spacer()

            Button {
                goToNext()
            } label: {
                HStack(spacing: 6) {
                    Text("Sonraki")
                    Image(systemName: "chevron.right")
                }
            }
            .buttonStyle(PillButtonStyle())
        }
    }

    // MARK: - İşlemler

    private func handleTap() {
        if esmaCount >= current.zikirSayisi {
            goToNext()
            return
        }
        withAnimation(.snappy(duration: 0.2)) {
            esmaCount += 1
        }
        bumpToday(1)
        if esmaCount >= current.zikirSayisi {
            Feedback.complete()
            let record = DhikrRecord(name: current.name, arabic: current.arabic, count: current.zikirSayisi)
            modelContext.insert(record)
            lastRecord = record
            let finishedIndex = index
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                if index == finishedIndex && esmaCount >= current.zikirSayisi {
                    goToNext()
                }
            }
        } else {
            Feedback.tap()
        }
    }

    private func undo() {
        guard esmaCount > 0 else { return }
        if esmaCount >= current.zikirSayisi, let record = lastRecord {
            // Dolan tur geri alınıyor; yeniden dolunca ikinci kez yazılmasın.
            modelContext.delete(record)
            lastRecord = nil
        }
        withAnimation(.snappy(duration: 0.2)) {
            esmaCount -= 1
        }
        bumpToday(-1)
        Feedback.tap()
    }

    private func goToNext() {
        withAnimation(.snappy(duration: 0.3)) {
            esmaCount = 0
            index = index >= esmaulHusnaList.count - 1 ? 0 : index + 1
        }
    }

    private func goToPrevious() {
        guard index > 0 else { return }
        withAnimation(.snappy(duration: 0.3)) {
            esmaCount = 0
            index -= 1
        }
    }

    private func bumpToday(_ delta: Int) {
        let stat = DailyStats.today(reusing: todayStat, in: modelContext)
        todayStat = stat
        stat.count = max(0, stat.count + delta)
    }
}

struct EsmaulHusnaListView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var palette
    @Binding var selectedIndex: Int
    @Binding var esmaCount: Int
    @State private var searchText = ""

    private var filtered: [EsmaName] {
        let query = searchText.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return esmaulHusnaList }
        return esmaulHusnaList.filter {
            $0.name.localizedStandardContains(query) || $0.meaning.localizedStandardContains(query)
        }
    }

    var body: some View {
        NavigationStack {
            List(filtered) { esma in
                Button {
                    selectedIndex = esma.id - 1
                    esmaCount = 0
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
}

#Preview {
    EsmaulHusnaView()
        .modelContainer(for: [DhikrRecord.self, DailyStat.self], inMemory: true)
}
