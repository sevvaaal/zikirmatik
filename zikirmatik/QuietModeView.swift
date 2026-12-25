import SwiftUI

/// Cami modu: ses çıkmaz, ekran kararır, ekranın her yeri sayar.
struct QuietModeView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    let title: String
    let count: Int
    /// 0 = sınırsız
    let target: Int
    /// Sayı hedefe kalanı mı gösteriyor.
    var isCountdown = false
    let onTap: () -> Void
    let onUndo: () -> Void

    @State private var previousBrightness: CGFloat?
    @ScaledMetric(relativeTo: .largeTitle) private var counterSize: CGFloat = 72

    private let ink = Color(red: 0.62, green: 0.58, blue: 0.5)

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 6) {
                Spacer()
                Text(title)
                    .font(.serif(.headline, .medium))
                    .multilineTextAlignment(.center)
                Text("\(count)")
                    .font(.serifSize(counterSize, .bold))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                if target > 0 {
                    Text(isCountdown ? "kaldı" : "/ \(target)")
                        .font(.serif(.footnote, .regular))
                        .monospacedDigit()
                }
                Spacer()
                Text("Cami modu: ses kapalı, ekran loş.\nSaymak için her yere dokun. Geri almak için sola kaydır, çıkmak için basılı tut.")
                    .font(.footnote)
                    .multilineTextAlignment(.center)
                    .padding(.bottom, 24)
            }
            .foregroundStyle(ink)
            .padding(.horizontal, 32)
            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: onTap)
        .onLongPressGesture(minimumDuration: 0.8) { dismiss() }
        .simultaneousGesture(
            DragGesture(minimumDistance: 50).onEnded { drag in
                if drag.translation.width < -70, abs(drag.translation.height) < 60 { onUndo() }
            }
        )
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .preferredColorScheme(.dark)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title) çek")
        .accessibilityValue(isCountdown ? "\(count) kaldı, hedef \(target)" : target > 0 ? "\(count), hedef \(target)" : "\(count)")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, onTap)
        .accessibilityAction(named: "Geri al", onUndo)
        .accessibilityAction(named: "Cami modundan çık") { dismiss() }
        .accessibilityAction(.escape) { dismiss() }
        .onAppear {
            Feedback.isQuiet = true
            dim()
        }
        .onDisappear {
            Feedback.isQuiet = false
            restoreBrightness()
        }
        .onChange(of: scenePhase) { _, phase in
            // Başka uygulamaya geçilince ekran karanlık kalmasın.
            if phase == .active { dim() } else { restoreBrightness() }
        }
    }

    private var screen: UIScreen? {
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first?.screen
    }

    private func dim() {
        guard previousBrightness == nil, let screen else { return }
        previousBrightness = screen.brightness
        screen.brightness = min(screen.brightness, 0.05)
    }

    private func restoreBrightness() {
        guard let previousBrightness else { return }
        screen?.brightness = previousBrightness
        self.previousBrightness = nil
    }
}

/// Sayaç ekranlarının başlığındaki cami modu düğmesi.
struct QuietModeButton: View {
    @Binding var isPresented: Bool

    var body: some View {
        Button {
            isPresented = true
        } label: {
            Image(systemName: "moon.fill")
                .frame(width: 20)
        }
        .buttonStyle(PillButtonStyle())
        .accessibilityLabel("Cami modu")
        .accessibilityHint("Sesi kapatır, ekranı karartır")
    }
}
