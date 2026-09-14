import SwiftUI
import UIKit

enum AppTheme: String, CaseIterable, Identifiable {
    case yesil, mavi, mor, kahve, turuncu

    var id: String { rawValue }

    var label: String {
        switch self {
        case .yesil: return "Yeşil"
        case .mavi: return "Mavi"
        case .mor: return "Mor"
        case .kahve: return "Kahverengi"
        case .turuncu: return "Turuncu"
        }
    }

    var color: Color {
        switch self {
        case .yesil: return .green
        case .mavi: return .blue
        case .mor: return .purple
        case .kahve: return .brown
        case .turuncu: return .orange
        }
    }
}

struct SettingsView: View {
    @AppStorage("themeColor") private var themeColorRaw = AppTheme.yesil.rawValue

    private var selectedTheme: AppTheme {
        AppTheme(rawValue: themeColorRaw) ?? .yesil
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Tema rengi") {
                    HStack(spacing: 20) {
                        ForEach(AppTheme.allCases) { theme in
                            Button {
                                themeColorRaw = theme.rawValue
                            } label: {
                                Circle()
                                    .fill(theme.color)
                                    .frame(width: 36, height: 36)
                                    .overlay(
                                        Circle()
                                            .stroke(Color.primary, lineWidth: selectedTheme == theme ? 3 : 0)
                                    )
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(theme.label)
                        }
                    }
                    .padding(.vertical, 8)
                }

                Section {
                    Button {
                        openAppSettings()
                    } label: {
                        Label("Yazı boyutunu ayarla", systemImage: "textformat.size")
                    }
                } footer: {
                    Text("iOS Ayarlar'dan bu uygulama için yazı boyutunu büyütebilirsin.")
                }
            }
            .navigationTitle("Ayarlar")
        }
    }

    private func openAppSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}

#Preview {
    SettingsView()
}
