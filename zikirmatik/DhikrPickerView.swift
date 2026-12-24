import SwiftUI
import SwiftData

struct DhikrPickerView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.palette) private var palette
    @Query(sort: \CustomDhikr.createdAt) private var customs: [CustomDhikr]

    let selectedKey: String
    let onSelect: (Dhikr) -> Void

    @State private var isAddPresented = false

    var body: some View {
        NavigationStack {
            List {
                Section("Zikirler") {
                    ForEach(DhikrLibrary.presets) { dhikr in
                        row(dhikr)
                    }
                }

                Section {
                    ForEach(customs) { custom in
                        row(DhikrLibrary.dhikr(for: custom))
                    }
                    .onDelete(perform: deleteCustoms)

                    Button {
                        isAddPresented = true
                    } label: {
                        Label("Yeni zikir ekle", systemImage: "plus.circle.fill")
                            .font(.serif(.body, .medium))
                    }
                    .listRowBackground(palette.surface)
                } header: {
                    Text("Kendi zikirlerin")
                } footer: {
                    if !customs.isEmpty {
                        Text("Silmek için sola kaydır.")
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(palette.background)
            .navigationTitle("Zikir seç")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Kapat") { dismiss() }
                }
            }
            .sheet(isPresented: $isAddPresented) {
                AddDhikrView { created in
                    onSelect(created)
                    dismiss()
                }
            }
        }
        .tint(palette.primary)
    }

    private func row(_ dhikr: Dhikr) -> some View {
        Button {
            onSelect(dhikr)
            dismiss()
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(dhikr.name)
                        .font(.serif(.headline, .medium))
                        .foregroundStyle(palette.ink)
                    if !dhikr.meaning.isEmpty {
                        Text(dhikr.meaning)
                            .font(.caption)
                            .foregroundStyle(palette.muted)
                            .lineLimit(2)
                    }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 3) {
                    if !dhikr.arabic.isEmpty {
                        Text(dhikr.arabic)
                            .font(.arabic(20))
                            .foregroundStyle(palette.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                    }
                    if dhikr.target > 0 {
                        Text("\(dhikr.target)")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(palette.muted)
                    } else {
                        Image(systemName: "infinity")
                            .font(.caption)
                            .foregroundStyle(palette.muted)
                    }
                }
                if dhikr.id == selectedKey {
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

    private func deleteCustoms(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(customs[index])
        }
    }
}

struct AddDhikrView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.palette) private var palette

    let onSave: (Dhikr) -> Void

    @State private var name = ""
    @State private var arabic = ""
    @State private var meaning = ""
    @State private var targetText = "33"
    @FocusState private var focused: Field?

    private enum Field { case name, arabic, meaning, target }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var targetValue: Int? {
        guard let value = Int(targetText), value > 0 else { return nil }
        return value
    }
    private var canSave: Bool { !trimmedName.isEmpty && targetValue != nil }

    var body: some View {
        NavigationStack {
            Form {
                Group {
                    Section("Zikir") {
                        TextField("Adı (örn. Yâ Latîf)", text: $name)
                            .focused($focused, equals: .name)
                            .submitLabel(.next)
                            .onSubmit { focused = .arabic }
                        TextField("Arapçası (isteğe bağlı)", text: $arabic)
                            .focused($focused, equals: .arabic)
                            .multilineTextAlignment(.trailing)
                            .submitLabel(.next)
                            .onSubmit { focused = .meaning }
                        TextField("Anlamı (isteğe bağlı)", text: $meaning)
                            .focused($focused, equals: .meaning)
                            .submitLabel(.next)
                            .onSubmit { focused = .target }
                    }
                    Section("Hedef") {
                        TextField("Tur başına sayı", text: $targetText)
                            .keyboardType(.numberPad)
                            .focused($focused, equals: .target)
                    }
                }
                .listRowBackground(palette.surface)
            }
            .scrollContentBackground(.hidden)
            .background(palette.background)
            .navigationTitle("Yeni zikir")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("İptal") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kaydet") { save() }
                        .disabled(!canSave)
                }
            }
            .onAppear { focused = .name }
        }
        .tint(palette.primary)
    }

    private func save() {
        guard let targetValue else { return }
        let custom = CustomDhikr(
            name: trimmedName,
            arabic: arabic.trimmingCharacters(in: .whitespacesAndNewlines),
            meaning: meaning.trimmingCharacters(in: .whitespacesAndNewlines),
            target: targetValue
        )
        modelContext.insert(custom)
        onSave(DhikrLibrary.dhikr(for: custom))
        dismiss()
    }
}
