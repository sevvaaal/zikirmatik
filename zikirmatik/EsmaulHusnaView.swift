import SwiftUI
import SwiftData
import UIKit
import AudioToolbox

struct EsmaulHusnaView: View {
    @Environment(\.modelContext) private var modelContext
    @AppStorage("esmaIndex") private var index = 0
    @AppStorage("esmaCount") private var esmaCount = 0
    @AppStorage("soundEnabled") private var soundEnabled = true
    @State private var isListPresented = false
    @ScaledMetric(relativeTo: .title) private var esmaNameFontSize: CGFloat = 40
    @ScaledMetric(relativeTo: .largeTitle) private var esmaCountFontSize: CGFloat = 70
    let generator = UIImpactFeedbackGenerator(style: .medium)
    let heavyGenerator = UIImpactFeedbackGenerator(style: .heavy)

    private var currentName: EsmaName { esmaulHusnaList[index] }

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Text("\(index + 1) / \(esmaulHusnaList.count)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                Text(currentName.name)
                    .font(.system(size: esmaNameFontSize, weight: .bold))
                    .multilineTextAlignment(.center)

                Text(currentName.meaning)
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)

                Text("Zikir sayısı: \(currentName.zikirSayisi)")
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                Spacer()

                Text("\(esmaCount)")
                    .font(.system(size: esmaCountFontSize, weight: .bold))

                Button(action: handleTap) {
                    Text("Zikir Çek")
                        .font(.title2)
                        .frame(maxWidth: .infinity)
                        .padding()
                }
                .buttonStyle(.borderedProminent)
                .padding(.horizontal)

                Spacer()

                HStack(spacing: 16) {
                    Button {
                        goToPrevious()
                    } label: {
                        Label("Geri", systemImage: "chevron.left")
                    }
                    .buttonStyle(.bordered)
                    .disabled(index == 0)

                    Button {
                        goToNext()
                    } label: {
                        Label("İleri (atla)", systemImage: "chevron.right")
                    }
                    .buttonStyle(.bordered)
                }
            }
            .padding()
            .navigationTitle("Esma-ül Hüsna")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        isListPresented = true
                    } label: {
                        Image(systemName: "list.bullet")
                    }
                }
            }
            .sheet(isPresented: $isListPresented) {
                EsmaulHusnaListView(selectedIndex: $index, esmaCount: $esmaCount)
            }
        }
    }

    private func handleTap() {
        esmaCount += 1
        if esmaCount == currentName.zikirSayisi {
            heavyGenerator.impactOccurred()
            if soundEnabled {
                AudioServicesPlaySystemSound(1057)
            }
            modelContext.insert(DhikrRecord(name: currentName.name, count: currentName.zikirSayisi))
            goToNext()
        } else {
            generator.impactOccurred()
        }
    }

    private func goToNext() {
        esmaCount = 0
        if index == esmaulHusnaList.count - 1 {
            index = 0
        } else {
            index += 1
        }
    }

    private func goToPrevious() {
        if index > 0 {
            esmaCount = 0
            index -= 1
        }
    }
}

struct EsmaulHusnaListView: View {
    @Binding var selectedIndex: Int
    @Binding var esmaCount: Int
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(esmaulHusnaList) { esma in
                Button {
                    selectedIndex = esma.id - 1
                    esmaCount = 0
                    dismiss()
                } label: {
                    HStack {
                        Text("\(esma.id).")
                            .foregroundStyle(.secondary)
                            .frame(width: 32, alignment: .leading)
                        VStack(alignment: .leading) {
                            Text(esma.name)
                                .font(.headline)
                            Text(esma.meaning)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("\(esma.zikirSayisi)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .buttonStyle(.plain)
            }
            .navigationTitle("Tüm İsimler")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Kapat") { dismiss() }
                }
            }
        }
    }
}

#Preview {
    EsmaulHusnaView()
        .modelContainer(for: DhikrRecord.self, inMemory: true)
}
