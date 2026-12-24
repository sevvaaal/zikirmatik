import SwiftUI
import SwiftData

struct DhikrPickerView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.palette) private var palette
    @Query(sort: \CustomDhikr.createdAt) private var customs: [CustomDhikr]

    let selectedKey: String
    let progress: [String: DhikrProgress]
    let onSelect: (Dhikr) -> Void
    let onEdit: (_ old: Dhikr, _ new: Dhikr) -> Void
    let onDelete: (Dhikr) -> Void

    @State private var isAddPresented = false
    @State private var editing: CustomDhikr?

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
                            .swipeActions(edge: .trailing) {
                                Button("Sil", role: .destructive) { delete(custom) }
                                    .tint(.red)
                                Button("Düzenle") { editing = custom }
                                    .tint(palette.primary)
                            }
                            .contextMenu {
                                Button {
                                    editing = custom
                                } label: {
                                    Label("Düzenle", systemImage: "pencil")
                                }
                                Button(role: .destructive) {
                                    delete(custom)
                                } label: {
                                    Label("Sil", systemImage: "trash")
                                }
                            }
                    }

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
                        Text("Düzenlemek ya da silmek için sola kaydır.")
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
                DhikrFormView { _, created in
                    onSelect(created)
                    dismiss()
                }
            }
            .sheet(item: $editing) { custom in
                DhikrFormView(editing: custom) { old, updated in
                    if let old { onEdit(old, updated) }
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
                    countLabel(dhikr)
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

    /// Hedef; yarım kalan sayım varsa "20 / 33" biçiminde kalınan yer.
    private func countLabel(_ dhikr: Dhikr) -> some View {
        let saved = progress[dhikr.id]
        let target = saved?.target ?? dhikr.target
        let count = saved?.count ?? 0
        return HStack(spacing: 3) {
            if count > 0 {
                Text("\(count)")
                    .fontWeight(.semibold)
                    .foregroundStyle(palette.primary)
                Text("/")
            }
            if target > 0 {
                Text("\(target)")
            } else {
                Image(systemName: "infinity")
            }
        }
        .font(.caption.monospacedDigit())
        .foregroundStyle(palette.muted)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel((count > 0 ? "\(count) çekildi, " : "") + (target > 0 ? "hedef \(target)" : "sınırsız"))
    }

    private func delete(_ custom: CustomDhikr) {
        onDelete(DhikrLibrary.dhikr(for: custom))
        modelContext.delete(custom)
    }
}

/// Yeni zikir ekleme ve var olanı düzenleme formu.
struct DhikrFormView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.palette) private var palette

    private let editing: CustomDhikr?
    /// Düzenlemede ilk değer zikrin eski hâlidir, yeni eklemede nil gelir.
    private let onSave: (_ old: Dhikr?, _ saved: Dhikr) -> Void

    @State private var name: String
    @State private var arabic: String
    @State private var meaning: String
    @State private var isInfinite: Bool
    @State private var targetText: String
    @FocusState private var focused: Field?

    init(editing: CustomDhikr? = nil, onSave: @escaping (_ old: Dhikr?, _ saved: Dhikr) -> Void) {
        self.editing = editing
        self.onSave = onSave
        let target = editing?.target ?? 33
        _name = State(initialValue: editing?.name ?? "")
        _arabic = State(initialValue: editing?.arabic ?? "")
        _meaning = State(initialValue: editing?.meaning ?? "")
        _isInfinite = State(initialValue: target <= 0)
        _targetText = State(initialValue: target > 0 ? "\(target)" : "33")
    }

    private enum Field { case name, arabic, meaning, target }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var targetValue: Int? {
        if isInfinite { return 0 }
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
                            .onSubmit { focused = isInfinite ? nil : .target }
                    }
                    Section("Hedef") {
                        Toggle("Sınırsız", isOn: $isInfinite)
                        if !isInfinite {
                            LabeledContent("Tur başına") {
                                TextField("Sayı", text: $targetText)
                                    .keyboardType(.numberPad)
                                    .multilineTextAlignment(.trailing)
                                    .focused($focused, equals: .target)
                            }
                        }
                    }
                }
                .listRowBackground(palette.surface)
            }
            .scrollContentBackground(.hidden)
            .background(palette.background)
            .navigationTitle(editing == nil ? "Yeni zikir" : "Zikri düzenle")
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
            .onAppear { if editing == nil { focused = .name } }
        }
        .tint(palette.primary)
    }

    private func save() {
        guard let targetValue else { return }
        let trimmedArabic = arabic.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedMeaning = meaning.trimmingCharacters(in: .whitespacesAndNewlines)

        if let editing {
            let old = DhikrLibrary.dhikr(for: editing)
            editing.name = trimmedName
            editing.arabic = trimmedArabic
            editing.meaning = trimmedMeaning
            editing.target = targetValue
            onSave(old, DhikrLibrary.dhikr(for: editing))
        } else {
            let custom = CustomDhikr(name: trimmedName, arabic: trimmedArabic, meaning: trimmedMeaning, target: targetValue)
            modelContext.insert(custom)
            onSave(nil, DhikrLibrary.dhikr(for: custom))
        }
        dismiss()
    }
}
