import SwiftUI
import SwiftData

struct TesbihatView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.palette) private var palette

    @AppStorage("tesbihatStep") private var step = 0
    @AppStorage("tesbihatCount") private var count = 0
    @AppStorage("tesbihatCompleted") private var completedSessions = 0
    @AppStorage("tesbihatSkipped") private var hasSkipped = false

    /// Son tamamlanan turun kaydı; tur geri alınırsa Geçmiş'ten silinir.
    @State private var lastRecord: DhikrRecord?
    @State private var isRestartPresented = false
    @ScaledMetric(relativeTo: .largeTitle) private var counterSize: CGFloat = 84
    @ScaledMetric(relativeTo: .title) private var arabicSize: CGFloat = 34

    private var steps: [TesbihatStep] { Tesbihat.steps }
    private var isFinished: Bool { session.isFinished }
    /// Tesbihatın durumu; kuralları Counting.swift'te.
    private var session: TesbihatSession {
        get { TesbihatSession(step: step, count: count, completed: completedSessions, hasSkipped: hasSkipped) }
        nonmutating set {
            step = newValue.step
            count = newValue.count
            completedSessions = newValue.completed
            hasSkipped = newValue.hasSkipped
        }
    }
    private var current: TesbihatStep { steps[min(max(step, 0), steps.count - 1)] }

    var body: some View {
        ZStack {
            palette.background.ignoresSafeArea()
            PatternBackground()

            VStack(spacing: 0) {
                header
                    .padding(.horizontal, 20)
                    .padding(.top, 8)

                stepIndicator
                    .padding(.horizontal, 28)
                    .padding(.top, 18)

                if isFinished {
                    finished
                } else {
                    title
                        .padding(.top, 22)
                        .padding(.horizontal, 28)
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                        .layoutPriority(1)

                    tapArea

                    controls
                        .padding(.horizontal, 20)
                        .padding(.bottom, 10)
                }
            }
        }
        .confirmationDialog("Tesbihat baştan başlasın mı?", isPresented: $isRestartPresented, titleVisibility: .visible) {
            Button("Baştan başla", role: .destructive) { restart() }
            Button("Vazgeç", role: .cancel) {}
        }
        .onAppear { Feedback.prepare() }
    }

    // MARK: - Parçalar

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Namaz Tesbihatı")
                    .font(.serif(.title2, .semibold))
                    .foregroundStyle(palette.ink)
                Text(isFinished ? (hasSkipped ? "Bitti" : "Tamamlandı") : "Adım \(step + 1) / \(steps.count)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(palette.muted)
            }
            Spacer()
            if !isFinished && (step > 0 || count > 0) {
                Button {
                    isRestartPresented = true
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                        .frame(width: 20)
                }
                .buttonStyle(PillButtonStyle())
                .accessibilityLabel("Baştan başla")
            }
        }
    }

    private var stepIndicator: some View {
        HStack(spacing: 8) {
            ForEach(steps) { item in
                VStack(spacing: 6) {
                    Capsule()
                        .fill(item.id < step ? palette.primary : (item.id == step ? palette.accent : palette.line))
                        .frame(height: 5)
                    Text(item.id == 3 ? "Tehlil" : "\(item.target)")
                        .font(.caption2)
                        .foregroundStyle(item.id == step ? palette.ink : palette.muted)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isFinished ? (hasSkipped ? "Tesbihat bitti, atlanan adım var" : "Tesbihat tamamlandı") : "Adım \(step + 1) / \(steps.count)")
    }

    private var title: some View {
        VStack(spacing: 10) {
            Text(current.arabic)
                .font(.arabic(current.id == 3 ? arabicSize * 0.62 : arabicSize))
                .foregroundStyle(palette.ink)
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .minimumScaleFactor(0.6)

            Text(current.name)
                .font(.serif(.title3, .semibold))
                .foregroundStyle(palette.primary)
                .multilineTextAlignment(.center)

            OrnamentDivider()

            Text(current.meaning)
                .font(.serif(.subheadline, .regular))
                .italic()
                .foregroundStyle(palette.muted)
                .multilineTextAlignment(.center)
                .lineLimit(5)
                .minimumScaleFactor(0.7)
        }
    }

    private var tapArea: some View {
        ZStack {
            BeadRing(total: current.target, filled: count)
                .padding(22)

            GeometryReader { geo in
                VStack(spacing: 2) {
                    Text("\(count)")
                        .font(.serifSize(min(counterSize, geo.size.width * 0.3), .bold))
                        .foregroundStyle(palette.ink)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    Text("/ \(current.target)")
                        .font(.serif(.footnote, .regular))
                        .foregroundStyle(palette.muted)
                        .monospacedDigit()
                }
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
        .accessibilityValue("\(count)")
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

            Button {
                skipStep()
            } label: {
                Label("Atla", systemImage: "chevron.right.2")
            }
            .buttonStyle(PillButtonStyle())
        }
    }

    private var finished: some View {
        VStack(spacing: 18) {
            Spacer()
            Image(systemName: hasSkipped ? "forward.end.circle" : "checkmark.seal.fill")
                .font(.system(size: 56))
                .foregroundStyle(palette.accent)
            Text(hasSkipped ? "Tesbihat bitti" : "Tesbihat tamamlandı")
                .font(.serif(.title, .semibold))
                .foregroundStyle(palette.ink)
            Text("Allah kabul etsin.")
                .font(.serif(.body, .regular))
                .italic()
                .foregroundStyle(palette.muted)
            if hasSkipped {
                Text("Atladığın adımlar olduğu için tamamlanan tesbihatlara eklenmedi.")
                    .font(.subheadline)
                    .foregroundStyle(palette.muted)
                    .multilineTextAlignment(.center)
            } else if completedSessions > 1 {
                Text("Toplam \(completedSessions) tesbihat")
                    .font(.caption)
                    .foregroundStyle(palette.muted)
            }
            Spacer()
            Button {
                restart()
            } label: {
                Label("Yeniden başla", systemImage: "arrow.counterclockwise")
            }
            .buttonStyle(PillButtonStyle(prominent: true))
            .padding(.bottom, 24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, 28)
    }

    // MARK: - İşlemler

    private func handleTap() {
        var next = session
        let result = next.tap()
        withAnimation(.snappy(duration: 0.2)) { session = next }
        guard result != .ignored else { return }
        DailyStats.add(1, in: modelContext)
        if result == .roundCompleted {
            completeStep()
        } else {
            Feedback.tap()
        }
    }

    private func completeStep() {
        Feedback.complete()
        let record = DhikrRecord(name: current.name, arabic: current.arabic, count: current.target)
        modelContext.insert(record)
        lastRecord = record
        let finishedStep = step
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            guard step == finishedStep else { return }
            withAnimation(.snappy(duration: 0.3)) { session.finishStep() }
        }
    }

    private func skipStep() {
        withAnimation(.snappy(duration: 0.3)) { session.skip() }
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
        DailyStats.add(-1, in: modelContext)
        Feedback.tap()
    }

    private func restart() {
        withAnimation(.snappy(duration: 0.3)) { session.restart() }
    }
}

#Preview {
    TesbihatView()
        .modelContainer(for: [DhikrRecord.self, DailyStat.self], inMemory: true)
}
