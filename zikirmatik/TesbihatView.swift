import SwiftUI
import SwiftData

struct TesbihatView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.palette) private var palette
    @Environment(\.scenePhase) private var scenePhase

    @AppStorage("tesbihatStep") private var step = 0
    @AppStorage("tesbihatCount") private var count = 0
    @AppStorage("tesbihatCompleted") private var completedSessions = 0
    @AppStorage(TesbihatSession.storageKey) private var progressData = Data()
    /// Son dokunuşun zamanı; uzun ara verildiyse eski vakitten kalma sayılır.
    @AppStorage("tesbihatLastTap") private var lastTap = 0.0

    /// Son tamamlanan turun kaydı; tur geri alınırsa Geçmiş'ten silinir.
    @State private var lastRecord: DhikrRecord?
    @State private var isRestartPresented = false
    @State private var isResumePresented = false
    @State private var isQuiet = false
    @ScaledMetric(relativeTo: .largeTitle) private var counterSize: CGFloat = 84
    @ScaledMetric(relativeTo: .title) private var arabicSize: CGFloat = 34

    private var statKey: String { "tesbihat:\(current.id)" }
    private var steps: [TesbihatStep] { Tesbihat.steps }
    private var isFinished: Bool { session.isFinished }
    private var hasSkipped: Bool { session.hasSkipped }
    /// Tesbihatın durumu; kuralları Counting.swift'te.
    private var session: TesbihatSession {
        get { TesbihatSession(step: step, count: count, completed: completedSessions, progress: TesbihatSession.decode(progressData, step: step)) }
        nonmutating set {
            step = newValue.step
            count = newValue.count
            completedSessions = newValue.completed
            progressData = TesbihatSession.encode(newValue.progress)
        }
    }
    private var current: TesbihatStep { steps[min(max(step, 0), steps.count - 1)] }

    var body: some View {
        ZStack {
            SkyBackground()

            VStack(spacing: 0) {
                header
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)

                stepIndicator
                    .padding(.horizontal, 28)
                    .padding(.top, 18)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)

                if isFinished {
                    finished
                } else {
                    title
                        .padding(.top, 22)
                        .padding(.horizontal, 28)
                        .dynamicTypeSize(...(current.reading == nil ? .xxxLarge : .xxLarge)) // tehlil uzun, küçük ekrana sığsın
                        .layoutPriority(1)

                    tapArea
                        .zIndex(-1) // ışık yazıların üstüne taşmasın

                    controls
                        .padding(.horizontal, 20)
                        .padding(.bottom, 10)
                        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                }
            }
        }
        .confirmationDialog("Tesbihat baştan başlasın mı?", isPresented: $isRestartPresented, titleVisibility: .visible) {
            Button("Baştan başla", role: .destructive) { restart() }
            Button("Vazgeç", role: .cancel) {}
        }
        .confirmationDialog("Yarım kalan bir tesbihatın var", isPresented: $isResumePresented, titleVisibility: .visible) {
            Button("Kaldığım yerden devam et") { lastTap = Date.now.timeIntervalSince1970 }
            Button("Baştan başla") { restart() }
        } message: {
            Text("\(step + 1). adımda, \(count) / \(current.target) sayısında kalmışsın.")
        }
        .fullScreenCover(isPresented: $isQuiet) {
            QuietModeView(
                title: isFinished ? "Tesbihat bitti" : current.name,
                count: isFinished ? 0 : count,
                target: isFinished ? 0 : current.target,
                onTap: handleTap,
                onUndo: undo
            )
        }
        .onAppear {
            Feedback.prepare()
            checkStaleSession()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { checkStaleSession() }
        }
    }

    // MARK: - Parçalar

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Namaz Tesbihatı")
                    .font(.serif(.title2, .semibold))
                    .foregroundStyle(palette.ink)
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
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
            if !isFinished {
                QuietModeButton(isPresented: $isQuiet)
            }
        }
    }

    private var stepIndicator: some View {
        HStack(spacing: 8) {
            ForEach(steps) { item in
                VStack(spacing: 6) {
                    Capsule()
                        .fill(session.progress.done.contains(item.id) ? palette.primary : (item.id == step ? palette.accent : palette.line))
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
                .font(.arabic(min(arabicSize, 42) * (current.id == 3 ? 0.62 : 1)))
                .foregroundStyle(palette.ink)
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .minimumScaleFactor(0.6)

            Text(current.name)
                .font(.serif(.title3, .semibold))
                .foregroundStyle(palette.primary)
                .multilineTextAlignment(.center)

            if let reading = current.reading {
                Text(reading)
                    .font(.serif(.subheadline, .regular))
                    .foregroundStyle(palette.ink)
                    .multilineTextAlignment(.center)
                    .lineLimit(5)
                    .minimumScaleFactor(0.7)
            }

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
                .padding(BeadRing.outerPadding)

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
        .frame(maxWidth: .infinity, minHeight: 92, maxHeight: .infinity) // uzun tehlil metni dokunma alanını yutmasın
        .contentShape(Rectangle())
        .onTapGesture { handleTap() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(current.name) çek")
        .accessibilityValue("\(count), hedef \(current.target)")
        .accessibilityAddTraits(.isButton)
    }

    private var controls: some View {
        // Yan sütunlar eşit genişlikte; ortadaki, düğmeler farklı boyda olsa da tam ortada kalır.
        HStack {
            Button {
                goBack()
            } label: {
                AdaptiveLabel(title: "Önceki", systemImage: "chevron.left")
            }
            .buttonStyle(PillButtonStyle())
            .disabled(!session.canGoBack)
            .accessibilityLabel("Önceki adım")
            .frame(maxWidth: .infinity, alignment: .leading)

            Button {
                undo()
            } label: {
                Image(systemName: "arrow.uturn.backward")
                    .frame(width: 20)
            }
            .buttonStyle(PillButtonStyle())
            .disabled(count == 0)
            .accessibilityLabel("Geri al")
            .layoutPriority(1)

            Button {
                skipStep()
            } label: {
                AdaptiveLabel(title: "Atla", systemImage: "chevron.right.2")
            }
            .buttonStyle(PillButtonStyle())
            .accessibilityLabel("Adımı atla")
            .frame(maxWidth: .infinity, alignment: .trailing)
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
            if hasSkipped {
                Button {
                    goBack()
                } label: {
                    Label("Önceki adıma dön", systemImage: "chevron.left")
                }
                .buttonStyle(PillButtonStyle())
            }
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
        lastTap = Date.now.timeIntervalSince1970
        guard result != .ignored else { return }
        DailyStats.add(1, for: statKey, in: modelContext)
        if result == .roundCompleted {
            completeStep()
        } else {
            Feedback.tap()
        }
    }

    private func completeStep() {
        Feedback.complete()
        let record = DhikrRecord(name: current.name, arabic: current.arabic, count: current.target, dhikrKey: statKey)
        modelContext.insert(record)
        lastRecord = record
        let finishedStep = step
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            guard step == finishedStep else { return }
            withAnimation(.snappy(duration: 0.3)) { session.finishStep() }
        }
    }

    private func skipStep() {
        lastTap = Date.now.timeIntervalSince1970
        withAnimation(.snappy(duration: 0.3)) { session.skip() }
    }

    private func goBack() {
        lastRecord = nil
        withAnimation(.snappy(duration: 0.3)) { session.back() }
    }

    private func checkStaleSession() {
        guard lastTap > 0, !isQuiet else { return }
        switch session.resume(after: Date.now.timeIntervalSince1970 - lastTap) {
        case .keep: break
        case .ask: isResumePresented = true
        case .restart: session.restart()
        }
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
        DailyStats.undo(for: statKey, in: modelContext)
        Feedback.tap()
    }

    private func restart() {
        withAnimation(.snappy(duration: 0.3)) { session.restart() }
    }
}

#Preview {
    TesbihatView()
        .modelContainer(for: [DhikrRecord.self, DailyStat.self, DhikrDay.self, LongGoal.self], inMemory: true)
}
