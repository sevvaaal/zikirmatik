import SwiftUI

/// Kullanım kılavuzu: ilk açılışta tam ekran, sonrasında Ayarlar'dan.
struct GuideView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var palette
    @State private var page = 0

    private struct Page: Identifiable {
        let id: Int
        let title: String
        let lines: [String]
    }

    private let pages: [Page] = [
        Page(id: 0, title: "Hoş geldin", lines: [
            "Zikirmatik; zikirlerini sayar, namaz tesbihatını adım adım yaptırır ve her günün kaydını tutar.",
            "Bu kılavuza istediğin zaman Ayarlar'dan dönebilirsin.",
        ]),
        Page(id: 1, title: "Zikir çekmek", lines: [
            "Halkanın olduğu geniş alana dokun; her dokunuş bir tane doldurur.",
            "Sol üstteki isimden zikri, sağ üstteki düğmeden hedefi seç: ∞ sınırsız, 33, 99, 100 ya da kendi sayın.",
            "Başka zikre geçersen sayın kaybolmaz; döndüğünde kaldığın yerden sürer.",
            "Yanlış dokunuşu \"Geri al\" siler. Sağ alttaki ⋯ menüsünden geri sayım, sıfırlama ve elle ekleme.",
            "Ay düğmesi cami modunu açar: ses çıkmaz, ekran kararır, her yere dokunarak sayarsın.",
        ]),
        Page(id: 2, title: "Kendi zikrin", lines: [
            "Zikir listesinin altındaki \"Yeni zikir ekle\" ile istediğin zikri kaydet.",
            "Arapçası ve anlamı isteğe bağlı; adı ve hedefi yeter. Hedefi sınırsız da bırakabilirsin.",
            "Düzenlemek ya da silmek için listede sola kaydır.",
        ]),
        Page(id: 3, title: "Namaz tesbihatı", lines: [
            "Tesbihatın 33'lük tesbih ve tehlil bölümü: 33 Sübhanallah, 33 Elhamdülillah, 33 Allahu Ekber ve tehlil sırayla gelir.",
            "Her adım dolunca kendiliğinden sonrakine geçer; üstteki çubuklar nerede olduğunu gösterir.",
            "Yarım kalırsa kaldığın yerden devam edersin; uzun ara verdiysen önce sorar.",
        ]),
        Page(id: 4, title: "Esmâ-ül Hüsnâ", lines: [
            "Allah'ın 99 ismi, her birinin anlamı ve ebced değerine dayanan geleneksel zikir sayısıyla.",
            "Sayı dolunca bir sonraki isme geçer. \"Liste\" düğmesinden arayıp istediğin isme atlayabilirsin.",
            "Başka isme geçersen yarım kalan sayın durur.",
        ]),
        Page(id: 5, title: "Geçmiş ve hedef", lines: [
            "Her dokunuş günün toplamına yazılır; tamamlanan turlar ayrıca listelenir.",
            "Günlük hedefini Ayarlar'dan belirle; halka bu hedefe göre dolar, seri ara vermeden zikir çektiğin günleri sayar.",
            "\"Hedef ekle\" ile 40 günde 10.000 salavat gibi uzun bir hedef koyabilirsin; ilerlemesi o zikri çekerken sayacın altında da görünür.",
            "Ayarlar'dan yedek alabilir; tema, ses, titreşim ve günlük hatırlatıcıyı düzenleyebilirsin.",
        ]),
    ]

    private var isLast: Bool { page == pages.count - 1 }

    var body: some View {
        ZStack {
            palette.background.ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    Text("Kullanım kılavuzu")
                        .font(.serif(.headline, .medium))
                        .foregroundStyle(palette.muted)
                    Spacer()
                    if !isLast {
                        Button {
                            dismiss()
                        } label: {
                            Text("Atla")
                                .font(.subheadline)
                                .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
                                .contentShape(Rectangle())
                        }
                        .foregroundStyle(palette.primary)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 12)

                TabView(selection: $page) {
                    ForEach(pages) { item in
                        pageView(item)
                            .tag(item.id)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))

                HStack(spacing: 8) {
                    ForEach(pages) { item in
                        Capsule()
                            .fill(item.id == page ? palette.accent : palette.line)
                            .frame(width: item.id == page ? 22 : 8, height: 8)
                            .animation(.snappy(duration: 0.25), value: page)
                    }
                }
                .padding(.top, 14)
                .padding(.bottom, 20)
                .accessibilityHidden(true)

                Button {
                    if isLast {
                        dismiss()
                    } else {
                        withAnimation { page += 1 }
                    }
                } label: {
                    Text(isLast ? "Başla" : "İleri")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(PillButtonStyle(prominent: true))
                .padding(.horizontal, 32)
                .padding(.bottom, 24)
            }
        }
    }

    private func pageView(_ item: Page) -> some View {
        GeometryReader { geo in
            ScrollView {
                pageContent(item)
                    .frame(minHeight: geo.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    private func pageContent(_ item: Page) -> some View {
        VStack(spacing: 22) {
            Spacer(minLength: 0)

            Image("kilavuz-\(item.id)")
                .resizable()
                .scaledToFit()
                .frame(maxWidth: 190, maxHeight: 132)
                .accessibilityHidden(true)

            Text(item.title)
                .font(.serif(.title, .semibold))
                .foregroundStyle(palette.ink)
                .multilineTextAlignment(.center)

            OrnamentDivider()

            VStack(alignment: .leading, spacing: 14) {
                ForEach(item.lines, id: \.self) { line in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Image(systemName: "diamond.fill")
                            .font(.system(size: 6))
                            .foregroundStyle(palette.accent)
                        Text(line)
                            .font(.body)
                            .foregroundStyle(palette.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card()

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 24)
    }
}

#Preview {
    GuideView()
}
