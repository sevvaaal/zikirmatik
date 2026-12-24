import Testing
@testable import zikirmatik

@MainActor
@Suite("Zikir sayacı")
struct DhikrCounterTests {
    @Test("Hedefe ulaşınca tur tamamlanır, sonraki dokunuş yeni turun ilkidir")
    func roundCompletesAndRestarts() {
        var counter = DhikrProgress(count: 32, rounds: 0, target: 33)
        #expect(counter.tap() == .roundCompleted)
        #expect(counter.rounds == 1)
        #expect(counter.tap() == .counted)
        #expect(counter.count == 1)
        #expect(counter.rounds == 1)
    }

    @Test("Sınırsız modda sayı sıfırlanmaz, her 33'te halka dolar")
    func infiniteKeepsCounting() {
        var counter = DhikrProgress(count: 0, rounds: 0, target: 0)
        let results = (1...70).map { _ in counter.tap() }
        #expect(counter.count == 70)
        #expect(counter.rounds == 0)
        #expect(results.indices.filter { results[$0] == .ringCompleted } == [32, 65])
    }

    @Test("Dolan turu geri alıp yeniden doldurmak tek tur sayılır")
    func undoReopensRound() {
        var counter = DhikrProgress(count: 32, rounds: 0, target: 33)
        _ = counter.tap()
        #expect(counter.undo() == true)
        #expect(counter.rounds == 0)
        #expect(counter.tap() == .roundCompleted)
        #expect(counter.rounds == 1)
    }

    @Test("Yarım sayımda ve sıfırda geri alma tur silmez")
    func undoWithinRound() {
        var counter = DhikrProgress(count: 1, rounds: 2, target: 33)
        #expect(counter.undo() == false)
        #expect(counter.undo() == false)
        #expect(counter == DhikrProgress(count: 0, rounds: 2, target: 33))
    }

    @Test("Hedef sayının altına inince biriken miktar Geçmiş için döner", arguments: [100, 0])
    func loweringTargetReturnsLeftover(oldTarget: Int) {
        var counter = DhikrProgress(count: 80, rounds: 0, target: oldTarget)
        #expect(counter.setTarget(33) == 80)
        #expect(counter == DhikrProgress(count: 0, rounds: 0, target: 33))
    }

    @Test("Yeni hedef sayıdan büyükse ya da sınırsızsa sayım sürer", arguments: [100, 0])
    func raisingTargetKeepsCount(newTarget: Int) {
        var counter = DhikrProgress(count: 20, rounds: 1, target: 33)
        #expect(counter.setTarget(newTarget) == 0)
        #expect(counter == DhikrProgress(count: 20, rounds: 1, target: newTarget))
    }

    @Test("Zaten kaydedilmiş dolu tur, hedef değişince ikinci kez sayılmaz", arguments: [10, 100, 0])
    func fullRoundIsNotSavedTwice(newTarget: Int) {
        var counter = DhikrProgress(count: 33, rounds: 1, target: 33)
        #expect(counter.setTarget(newTarget) == 0)
        #expect(counter.count == 0)
    }

    @Test("Sıfırlarken yalnız sınırsız sayım Geçmiş'e gider")
    func resetLeftover() {
        var infinite = DhikrProgress(count: 47, rounds: 0, target: 0)
        #expect(infinite.reset() == 47)
        var limited = DhikrProgress(count: 20, rounds: 3, target: 33)
        #expect(limited.reset() == 0)
        #expect(limited == DhikrProgress(count: 0, rounds: 0, target: 33))
    }

    @Test("Kaldığı yer saklanıp geri okunur")
    func progressRoundTrip() {
        let all = ["preset:subhanallah": DhikrProgress(count: 20, rounds: 2, target: 33)]
        #expect(DhikrProgress.decode(DhikrProgress.encode(all)) == all)
        #expect(DhikrProgress.decode(.init()).isEmpty)
    }
}

@MainActor
@Suite("Namaz tesbihatı")
struct TesbihatTests {
    private func tap(_ session: inout TesbihatSession, _ times: Int) {
        for _ in 0..<times { _ = session.tap() }
    }

    @Test("Adım dolduktan hemen sonraki hızlı dokunuş yeni adıma sayılır")
    func fastTapIsCounted() {
        var session = TesbihatSession()
        tap(&session, 34)
        #expect(session.step == 1)
        #expect(session.count == 1)
    }

    @Test("Hızlı fazla dokunuş tehlili kendiliğinden tamamlamaz")
    func fastTapDoesNotCompleteTehlil() {
        var session = TesbihatSession(step: 2, count: 33)
        #expect(session.tap() == .ignored)
        #expect(session.step == 3)
        #expect(session.count == 0)
        #expect(session.tap() == .roundCompleted)
    }

    @Test("Baştan sona çekilen tesbihat bir kez sayılır")
    func fullSessionCountsOnce() {
        var session = TesbihatSession()
        for target in session.targets {
            tap(&session, target)
            session.finishStep()
        }
        #expect(session.isFinished)
        #expect(session.completed == 1)
        #expect(session.tap() == .ignored)
        #expect(session.completed == 1)
    }

    @Test("Adım atlanırsa tesbihat tamamlanmış sayılmaz")
    func skippingDoesNotComplete() {
        var session = TesbihatSession(completed: 5)
        for _ in session.targets { session.skip() }
        #expect(session.isFinished)
        #expect(session.hasSkipped)
        #expect(session.completed == 5)
        session.restart()
        #expect(session == TesbihatSession(completed: 5))
    }

    @Test("Dolmuş adımda Atla'ya basmak atlama sayılmaz")
    func skippingFullStepIsNotSkip() {
        var session = TesbihatSession(step: 3, count: 1)
        session.skip()
        #expect(session.completed == 1)
    }

    @Test("Bekleyen geçiş, dolmamış adımı ilerletmez")
    func finishStepNeedsFullStep() {
        var session = TesbihatSession(step: 0, count: 32)
        session.finishStep()
        #expect(session.step == 0)
        #expect(session.count == 32)
    }
}

@MainActor
@Suite("Esmâ-ül Hüsnâ")
struct EsmaTests {
    @Test("Başka isme geçip dönünce yarım sayım durur")
    func partialCountIsRemembered() {
        var session = EsmaSession(index: 13, count: 1200, targets: Array(repeating: 1281, count: 99))
        session.next()
        #expect(session.count == 0)
        session.previous()
        #expect(session.index == 13)
        #expect(session.count == 1200)
        session.go(to: 50)
        session.go(to: 13)
        #expect(session.count == 1200)
    }

    @Test("Listeden aynı ismi seçmek sayımı silmez")
    func selectingSameNameKeepsCount() {
        var session = EsmaSession(index: 4, count: 60)
        session.go(to: 4)
        #expect(session.count == 60)
    }

    @Test("Tamamlanan isim dönüşte sıfırdan başlar")
    func completedNameStartsOver() {
        var session = EsmaSession(index: 0, count: 65, targets: [66, 298])
        #expect(session.tap() == .roundCompleted)
        session.finishName()
        #expect(session.index == 1)
        session.previous()
        #expect(session.count == 0)
    }

    @Test("İsim dolduktan hemen sonraki dokunuş sonraki isme sayılır")
    func fastTapIsCounted() {
        var session = EsmaSession(index: 0, count: 66, targets: [66, 298])
        #expect(session.tap() == .counted)
        #expect(session.index == 1)
        #expect(session.count == 1)
    }

    @Test("Son isimden sonra başa döner, ilk isimden geri gidilmez")
    func edges() {
        var session = EsmaSession(index: 98)
        session.next()
        #expect(session.index == 0)
        session.previous()
        #expect(session.index == 0)
    }

    @Test("Yarım sayımlar saklanıp geri okunur")
    func savedRoundTrip() {
        #expect(EsmaSession.decode(EsmaSession.encode([13: 1200, 4: 7])) == [13: 1200, 4: 7])
    }
}
