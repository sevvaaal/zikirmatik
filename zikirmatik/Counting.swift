import Foundation

// Üç sayacın kuralları. Ekranlardan ayrı durur ki testlerle denetlenebilsin.

enum TapResult {
    /// Dokunuş sayılmadı.
    case ignored
    case counted
    /// Sınırsız modda 33'lük halka doldu.
    case ringCompleted
    /// Hedefe ulaşıldı.
    case roundCompleted
}

// MARK: - Zikir

extension DhikrProgress {
    /// Sınırsız modda halka 33'lük turlar hâlinde dolar, sayı ise durmadan artar.
    static let infiniteRingBeads = 33

    var isInfinite: Bool { target <= 0 }
    var isRoundFull: Bool { !isInfinite && count >= target }

    mutating func tap() -> TapResult {
        // Önceki tur ekranda dolu hâlde bekliyorsa yeni tura geç.
        finishRound()
        count += 1
        if isRoundFull {
            rounds += 1
            return .roundCompleted
        }
        return isInfinite && count % Self.infiniteRingBeads == 0 ? .ringCompleted : .counted
    }

    /// Dolu turu kapatır; tur dolmadıysa bir şey yapmaz.
    mutating func finishRound() {
        if isRoundFull { count = 0 }
    }

    /// Tamamlanmış bir tur geri alındıysa true döner; o turun kaydı da silinmelidir.
    mutating func undo() -> Bool {
        guard count > 0 else { return false }
        let reopensRound = isRoundFull
        if reopensRound { rounds = max(0, rounds - 1) }
        count -= 1
        return reopensRound
    }

    /// Hedefi değiştirir. Sayı yeni hedefe sığmıyorsa sıfırlanır ve Geçmiş'e yazılacak miktar döner.
    mutating func setTarget(_ value: Int) -> Int {
        finishRound()
        var leftover = 0
        if value > 0 && count >= value {
            leftover = count
            count = 0
        }
        target = value
        return leftover
    }

    /// Sayacı sıfırlar; sınırsız modda Geçmiş'e yazılacak miktarı döner.
    mutating func reset() -> Int {
        let leftover = isInfinite ? count : 0
        count = 0
        rounds = 0
        return leftover
    }
}

// MARK: - Namaz tesbihatı

struct TesbihatSession: Equatable {
    static let storageKey = "tesbihatProgress"
    /// Bu kadar aradan sonra yarım tesbihat büyük ihtimalle önceki vakte aittir.
    static let staleAfter: TimeInterval = 60 * 60

    /// Adımlar arasında gidip gelince kaybolmaması gerekenler.
    struct Progress: Codable, Equatable {
        /// Dolan adımlar.
        var done: Set<Int> = []
        /// Yarım bırakılan adımların sayısı.
        var partial: [Int: Int] = [:]
    }

    enum Resume { case keep, ask, restart }

    var step = 0
    var count = 0
    /// Hiçbir adımı atlanmadan bitirilen tesbihat sayısı.
    var completed = 0
    var progress = Progress()
    var targets = Tesbihat.steps.map(\.target)

    var isFinished: Bool { step >= targets.count }
    var hasSkipped: Bool { (0..<min(step, targets.count)).contains { !progress.done.contains($0) } }
    /// Tamamlanmış tesbihata geri dönülmez; ikinci kez sayılmasın.
    var canGoBack: Bool { step > 0 && (!isFinished || hasSkipped) }
    private var isStepFull: Bool { !isFinished && count >= targets[step] }

    mutating func tap() -> TapResult {
        guard !isFinished else { return .ignored }
        if isStepFull {
            move(to: step + 1)
            // Hızlı çekerken gelen fazla dokunuş yeni adıma sayılır. Tehlil gibi tek seferlik
            // adımda sayılmaz; yoksa okunmadan tamamlanmış olur.
            guard !isFinished, targets[step] > 1 else { return .ignored }
        }
        count += 1
        guard isStepFull else { return .counted }
        progress.done.insert(step)
        return .roundCompleted
    }

    /// Dolan adımdan sonrakine geçer.
    mutating func finishStep() {
        if isStepFull { move(to: step + 1) }
    }

    mutating func skip() {
        guard !isFinished else { return }
        move(to: step + 1)
    }

    mutating func back() {
        guard canGoBack else { return }
        move(to: step - 1)
    }

    mutating func undo() -> Bool {
        guard !isFinished, count > 0 else { return false }
        let reopensStep = isStepFull
        if reopensStep { progress.done.remove(step) }
        count -= 1
        return reopensStep
    }

    mutating func restart() {
        step = 0
        count = 0
        progress = Progress()
    }

    /// Uzun aradan sonra dönülünce: yarım kaldıysa sorulur, bitmişse baştan başlar.
    func resume(after elapsed: TimeInterval) -> Resume {
        guard elapsed > Self.staleAfter, step > 0 || count > 0 else { return .keep }
        return isFinished ? .restart : .ask
    }

    private mutating func move(to newStep: Int) {
        if !isFinished { progress.partial[step] = count > 0 && !isStepFull ? count : nil }
        step = newStep
        count = progress.partial.removeValue(forKey: newStep) ?? 0
        if isFinished && !hasSkipped { completed += 1 }
    }

    static func decode(_ data: Data, step: Int) -> Progress {
        // Eski sürümde bu bilgi yoktu; geçilen adımlar yapılmış sayılır.
        (try? JSONDecoder().decode(Progress.self, from: data)) ?? Progress(done: Set(0..<max(step, 0)))
    }

    static func encode(_ progress: Progress) -> Data {
        (try? JSONEncoder().encode(progress)) ?? Data()
    }
}

// MARK: - Esmâ-ül Hüsnâ

struct EsmaSession: Equatable {
    static let storageKey = "esmaProgress"

    var index = 0
    var count = 0
    /// Başka isme geçilince yarım kalan sayımlar (isim sırası: sayı).
    var saved: [Int: Int] = [:]
    var targets = esmaulHusnaList.map(\.zikirSayisi)

    private var isFull: Bool { count >= targets[index] }

    mutating func tap() -> TapResult {
        if isFull { next() }
        count += 1
        return isFull ? .roundCompleted : .counted
    }

    /// Dolan isimden sonrakine geçer.
    mutating func finishName() {
        if isFull { next() }
    }

    mutating func undo() -> Bool {
        guard count > 0 else { return false }
        let reopensName = isFull
        count -= 1
        return reopensName
    }

    mutating func next() { go(to: index >= targets.count - 1 ? 0 : index + 1) }

    mutating func previous() { go(to: index - 1) }

    mutating func go(to newIndex: Int) {
        guard targets.indices.contains(newIndex), newIndex != index else { return }
        saved[index] = count > 0 && !isFull ? count : nil
        index = newIndex
        count = saved.removeValue(forKey: newIndex) ?? 0
    }

    static func decode(_ data: Data) -> [Int: Int] {
        (try? JSONDecoder().decode([Int: Int].self, from: data)) ?? [:]
    }

    static func encode(_ saved: [Int: Int]) -> Data {
        (try? JSONEncoder().encode(saved)) ?? Data()
    }
}
