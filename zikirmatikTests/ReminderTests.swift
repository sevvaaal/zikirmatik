import Foundation
import Testing
import UserNotifications
@testable import zikirmatik

@MainActor
@Suite("Hatırlatıcı")
struct ReminderTests {
    /// 24 Aralık 2026 Perşembe.
    private func time(_ hour: Int, _ minute: Int = 0) -> Date {
        Calendar(identifier: .gregorian).date(from: DateComponents(year: 2026, month: 12, day: 24, hour: hour, minute: minute))!
    }

    private func oneOffs(_ requests: [UNNotificationRequest]) -> [DateComponents] {
        requests.compactMap { $0.trigger as? UNCalendarNotificationTrigger }.filter { !$0.repeats }.map(\.dateComponents)
    }

    @Test("Hedef dolmadıysa haftanın her günü tekrarlar")
    func repeatsEveryDay() {
        let requests = Reminder.requests(minutes: 21 * 60 + 30, isGoalMet: false, now: time(10), startHour: 0)
        let triggers = requests.compactMap { $0.trigger as? UNCalendarNotificationTrigger }
        #expect(Set(requests.map(\.identifier)).count == 7)
        #expect(triggers.filter(\.repeats).compactMap(\.dateComponents.weekday).sorted() == Array(1...7))
        #expect(triggers.allSatisfy { $0.dateComponents.hour == 21 && $0.dateComponents.minute == 30 })
    }

    @Test("Hedef dolduysa bugünkü bildirim atlanır, sonraki dört hafta kurulur")
    func skipsToday() {
        let requests = Reminder.requests(minutes: 21 * 60, isGoalMet: true, now: time(10), startHour: 0)
        let later = oneOffs(requests)
        #expect(later.map(\.day) == [31, 7, 14, 21])
        #expect(later.first?.month == 12 && later.first?.hour == 21)
        #expect(later.allSatisfy { $0.calendar?.identifier == .gregorian })
        #expect(requests.count == 10)
        #expect(Set(requests.map(\.identifier)).count == 10)
    }

    @Test("Bugünün saati geçtiyse yarınki bildirime dokunmaz")
    func keepsTomorrow() {
        #expect(oneOffs(Reminder.requests(minutes: 21 * 60, isGoalMet: true, now: time(22), startHour: 0)).isEmpty)
    }

    @Test("Gün geç başlıyorsa gece bildirimi hâlâ bugüne aittir")
    func lateDayStart() {
        let later = oneOffs(Reminder.requests(minutes: 60, isGoalMet: true, now: time(22), startHour: 3))
        #expect(later.first?.day == 1 && later.first?.month == 1 && later.first?.year == 2027)
    }
}
