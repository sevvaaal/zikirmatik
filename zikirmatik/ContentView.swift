import SwiftUI
import UIKit
import AudioToolbox
import SwiftData

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @AppStorage("count") private var count = 0
    @AppStorage("completedRounds") private var completedRounds = 0
    @AppStorage("totalDhikrCount") private var totalDhikrCount = 0
    @AppStorage("selectedDhikr") private var selectedDhikr = "Sübhanallah"
    @AppStorage("customDhikr") private var customDhikr = ""
    @AppStorage("target") private var target = 33
    @AppStorage("isCountdown") private var isCountdown = false
    @AppStorage("soundEnabled") private var soundEnabled = true
    @FocusState private var isTextFieldFocused: Bool
    @State private var isCustomTargetPresented = false
    @State private var customTargetInput = ""
    @State private var isResetTotalConfirmationPresented = false
    @ScaledMetric(relativeTo: .largeTitle) private var counterFontSize: CGFloat = 80

    let dhikrOptions = ["Sübhanallah", "Elhamdülillah", "Allahu Ekber", "La ilahe illallah", "İstiğfar", "Diğer"]
    let targetPresets = [33, 99, 100]
    let generator = UIImpactFeedbackGenerator(style: .medium)
    let heavyGenerator = UIImpactFeedbackGenerator(style: .heavy)

    private var displayedCount: Int {
        isCountdown ? target - count : count
    }

    var body: some View {
        VStack(spacing: 20) {
            Picker("Zikir", selection: $selectedDhikr) {
                ForEach(dhikrOptions, id: \.self) { option in
                    Text(option)
                }
            }
            .pickerStyle(.menu)

            if selectedDhikr == "Diğer" {
                TextField("Zikri yaz", text: $customDhikr)
                    .textFieldStyle(.roundedBorder)
                    .padding(.horizontal)
                    .focused($isTextFieldFocused)
                    .submitLabel(.done)
                    .onSubmit {
                        isTextFieldFocused = false
                    }
            }

            HStack(spacing: 12) {
                Menu {
                    ForEach(targetPresets, id: \.self) { preset in
                        Button("\(preset)") { setTarget(preset) }
                    }
                    Button("Özel...") {
                        customTargetInput = "\(target)"
                        isCustomTargetPresented = true
                    }
                } label: {
                    Label("Hedef: \(target)", systemImage: "target")
                }
                .buttonStyle(.bordered)

                Button {
                    isCountdown.toggle()
                    count = 0
                } label: {
                    Label(isCountdown ? "Geri sayım" : "İleri sayım", systemImage: isCountdown ? "arrow.down" : "arrow.up")
                }
                .buttonStyle(.bordered)

                Button {
                    soundEnabled.toggle()
                } label: {
                    Image(systemName: soundEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                }
                .buttonStyle(.bordered)
            }
            .font(.footnote)

            Text("Tamamlanan tur: \(completedRounds)")
                .font(.headline)
                .foregroundStyle(.secondary)

            HStack(spacing: 6) {
                Text("Toplam zikir: \(totalDhikrCount)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                Button {
                    isResetTotalConfirmationPresented = true
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.footnote)
                }
            }

            Text("\(displayedCount)")
                .font(.system(size: counterFontSize, weight: .bold))

            Button(action: handleTap) {
                Text("Zikir Çek")
                    .font(.title)
                    .padding()
            }
        }
        .padding()
        .onTapGesture {
            isTextFieldFocused = false
        }
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
        }
        .alert("Özel hedef", isPresented: $isCustomTargetPresented) {
            TextField("Sayı", text: $customTargetInput)
                .keyboardType(.numberPad)
            Button("Tamam") {
                if let value = Int(customTargetInput), value > 0 {
                    setTarget(value)
                }
            }
            Button("İptal", role: .cancel) {}
        }
        .alert("Toplam zikir sıfırlansın mı?", isPresented: $isResetTotalConfirmationPresented) {
            Button("Sıfırla", role: .destructive) {
                totalDhikrCount = 0
            }
            Button("İptal", role: .cancel) {}
        }
    }

    private func setTarget(_ value: Int) {
        target = value
        count = 0
    }

    private func handleTap() {
        count += 1
        totalDhikrCount += 1
        if count == target {
            heavyGenerator.impactOccurred()
            if soundEnabled {
                AudioServicesPlaySystemSound(1057)
            }
            completedRounds += 1
            let effectiveName = selectedDhikr == "Diğer" && !customDhikr.isEmpty ? customDhikr : selectedDhikr
            modelContext.insert(DhikrRecord(name: effectiveName, count: target))
            count = 0
        } else {
            generator.impactOccurred()
        }
    }
}

#Preview {
    ContentView()
}
