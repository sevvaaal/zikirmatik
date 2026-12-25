import Foundation

struct Dhikr: Identifiable, Hashable {
    /// "preset:<ad>" ya da "custom:<uuid>"
    let id: String
    let name: String
    let arabic: String
    /// Arapçasının Türkçe harflerle okunuşu.
    var reading: String?
    let meaning: String
    /// 0 = sınırsız (hedefsiz sayım)
    let target: Int
}

enum DhikrLibrary {
    static let defaultKey = "preset:serbest"

    static let presets: [Dhikr] = [
        Dhikr(id: "preset:serbest", name: "Serbest zikir", arabic: "ذِكْرُ اللّٰه", meaning: "Hedef yok, dilediğin kadar çek", target: 0),
        Dhikr(id: "preset:subhanallah", name: "Sübhanallah", arabic: "سُبْحَانَ الله", reading: "Sübhanallah", meaning: "Allah her türlü eksiklikten uzaktır", target: 33),
        Dhikr(id: "preset:elhamdulillah", name: "Elhamdülillah", arabic: "اَلْحَمْدُ لِلّٰهِ", reading: "Elhamdülillah", meaning: "Hamd Allah'a mahsustur", target: 33),
        Dhikr(id: "preset:allahuekber", name: "Allahu Ekber", arabic: "اَللّٰهُ أَكْبَر", reading: "Allahu Ekber", meaning: "Allah en büyüktür", target: 33),
        Dhikr(id: "preset:lailaheillallah", name: "Lâ ilâhe illallah", arabic: "لَا إِلٰهَ إِلَّا الله", reading: "Lâ ilâhe illallah", meaning: "Allah'tan başka ilah yoktur", target: 100),
        Dhikr(id: "preset:estagfirullah", name: "Estağfirullah", arabic: "أَسْتَغْفِرُ الله", reading: "Estağfirullah", meaning: "Allah'tan bağışlanma dilerim", target: 100),
        Dhikr(id: "preset:salavat", name: "Salavat-ı Şerife", arabic: "اَللّٰهُمَّ صَلِّ عَلَى سَيِّدِنَا مُحَمَّد", reading: "Allâhümme salli alâ seyyidinâ Muhammed", meaning: "Allah'ım, Efendimiz Muhammed'e salât eyle", target: 100),
        Dhikr(id: "preset:subhanallahivebihamdihi", name: "Sübhânallâhi ve bihamdihî", arabic: "سُبْحَانَ اللهِ وَبِحَمْدِهِ", reading: "Sübhânallâhi ve bihamdihî", meaning: "Allah'ı hamd ile tesbih ederim", target: 100),
        Dhikr(id: "preset:lahavle", name: "Lâ havle ve lâ kuvvete illâ billâh", arabic: "لَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِالله", reading: "Lâ havle ve lâ kuvvete illâ billâh", meaning: "Güç ve kuvvet ancak Allah'tandır", target: 100),
        Dhikr(id: "preset:hasbunallah", name: "Hasbünallâhü ve ni'mel vekîl", arabic: "حَسْبُنَا اللهُ وَنِعْمَ الْوَكِيل", reading: "Hasbünallâhü ve ni'mel vekîl", meaning: "Allah bize yeter, O ne güzel vekildir", target: 100),
        Dhikr(id: "preset:bismillah", name: "Bismillâhir\u{00AD}rahmânirrahîm", arabic: "بِسْمِ اللهِ الرَّحْمٰنِ الرَّحِيم", reading: "Bismillâhir\u{00AD}rahmânirrahîm", meaning: "Rahmân ve Rahîm olan Allah'ın adıyla", target: 21),
    ]

    static func key(for custom: CustomDhikr) -> String {
        "custom:\(custom.id.uuidString)"
    }

    static func dhikr(for custom: CustomDhikr) -> Dhikr {
        Dhikr(id: key(for: custom), name: custom.name, arabic: custom.arabic, meaning: custom.meaning, target: max(custom.target, 0))
    }

    /// Seçili anahtarı çözer; silinmiş bir özel zikre işaret ediyorsa varsayılana döner.
    static func resolve(_ key: String, customs: [CustomDhikr]) -> Dhikr {
        if let preset = presets.first(where: { $0.id == key }) { return preset }
        if let custom = customs.first(where: { self.key(for: $0) == key }) { return dhikr(for: custom) }
        return presets[0]
    }
}

struct TesbihatStep: Identifiable {
    let id: Int
    let name: String
    let arabic: String
    /// Adı okunuşundan farklı olan adımlarda Türkçe harflerle okunuşu.
    var reading: String?
    let meaning: String
    let target: Int
}

/// Namaz sonrası tesbihat: 33 Sübhanallah, 33 Elhamdülillah, 33 Allahu Ekber ve tehlil.
enum Tesbihat {
    static let steps: [TesbihatStep] = [
        TesbihatStep(id: 0, name: "Sübhanallah", arabic: "سُبْحَانَ الله", meaning: "Allah her türlü eksiklikten uzaktır", target: 33),
        TesbihatStep(id: 1, name: "Elhamdülillah", arabic: "اَلْحَمْدُ لِلّٰهِ", meaning: "Hamd Allah'a mahsustur", target: 33),
        TesbihatStep(id: 2, name: "Allahu Ekber", arabic: "اَللّٰهُ أَكْبَر", meaning: "Allah en büyüktür", target: 33),
        TesbihatStep(
            id: 3,
            name: "Tehlil",
            arabic: "لَا إِلٰهَ إِلَّا اللهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِير",
            reading: "Lâ ilâhe illallâhü vahdehû lâ şerîke leh, lehül mülkü ve lehül hamdü ve hüve alâ külli şey'in kadîr",
            meaning: "Allah'tan başka ilah yoktur; O tektir, ortağı yoktur. Mülk O'nundur, hamd O'na mahsustur. O her şeye kadirdir.",
            target: 1
        ),
    ]
}
