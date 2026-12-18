import Foundation
import XCTest
@testable import TeklifCore

final class PaymentDueTests: XCTestCase {
    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Istanbul")!
        return c
    }
    private func date(_ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }
    private func openQuote() -> Quote {
        var q = Quote(trade: .climate, customer: "İpek", items: [LineItem(name: "Montaj", price: "4500")])
        q.status = .approved
        q.paymentDue = PaymentDue(date: date(31), minute: 561, now: date(20), calendar: calendar)
        return q
    }

    func testLocalDaysAndInclusiveSevenDayWindow() {
        let due = openQuote().paymentDue!
        XCTAssertEqual(due.state(at: date(23,23,59), calendar: calendar), .later)
        XCTAssertEqual(due.state(at: date(24), calendar: calendar), .soon)
        XCTAssertEqual(due.state(at: date(30,23,59), calendar: calendar), .soon)
        XCTAssertEqual(due.state(at: date(31,23,59), calendar: calendar), .today)
        XCTAssertEqual(due.state(at: date(32), calendar: calendar), .late)
    }

    func testOnlyFutureEventsAndNoPrivateInformation() {
        let q = openQuote()
        let all = PaymentAlert.upcoming([q], now: date(20), calendar: calendar)
        XCTAssertEqual(all.map(\.fire), [date(30,9,21),date(31,9,21),date(32,9,21)])
        XCTAssertEqual(all.map(\.stage), [.tomorrow,.today,.late])
        XCTAssertEqual(Set(all.map(\.id)).count, 3)
        XCTAssertTrue(all[0].body.contains(q.reference))
        XCTAssertFalse(all[0].body.contains(q.customer))
        XCTAssertFalse(all[0].body.contains("TL"))
        XCTAssertEqual(PaymentAlert.upcoming([q], now: date(31,9,21), calendar: calendar), [all.last!])
        XCTAssertTrue(PaymentAlert.upcoming([q], now: date(32,10), calendar: calendar).isEmpty)
    }

    func testFollowUpOnOldDebtIsFixedAtSaveTime() {
        var q = openQuote()
        q.paymentDue = PaymentDue(date: date(1), minute: 540, now: date(10,11), calendar: calendar)
        let all = PaymentAlert.upcoming([q], now: date(10,11), calendar: calendar)
        XCTAssertEqual(all.map(\.fire), [date(11,9)])
        XCTAssertEqual(all.first?.stage, .late)
        XCTAssertTrue(PaymentAlert.upcoming([q], now: date(12), calendar: calendar).isEmpty)
    }

    func testOldArchiveRoundTripAndCopy() throws {
        var q = openQuote()
        let restored = try JSONDecoder().decode(Quote.self, from: JSONEncoder().encode(q))
        XCTAssertEqual(restored, q)
        XCTAssertNil(restored.copyForNewCustomer().paymentDue)
        q.paymentDue = nil
        let old = try JSONEncoder().encode(q)
        XCTAssertFalse(String(decoding:old, as: UTF8.self).contains("paymentDue"))
        XCTAssertNil(try JSONDecoder().decode(Quote.self, from: old).paymentDue)
    }

    func testPartialPaymentSettlementCorrectionAndInactiveQuotes() throws {
        var q = openQuote()
        func planned() -> [PaymentAlert] { PaymentAlert.upcoming([q], now: date(24), calendar: calendar) }
        let first = planned()
        try q.recordPayment(QuotePayment(kind: .deposit, amount: 2000, date: date(21)), today: date(24))
        XCTAssertEqual(q.remaining, 2500)
        XCTAssertEqual(planned(), first)
        let rest = QuotePayment(kind: .partial, amount: 2500, date: date(22))
        try q.recordPayment(rest, today: date(24))
        XCTAssertNil(q.openDue)
        XCTAssertTrue(planned().isEmpty)
        try q.removePayment(rest.id)
        XCTAssertEqual(planned(), first)
        for status in [QuoteStatus.rejected, .pending] {
            q.status = status
            XCTAssertNil(q.openDue)
            XCTAssertTrue(planned().isEmpty)
        }
    }

    func testChangeDayMuteRemoveAndOrdering() {
        var q = openQuote()
        let original = PaymentAlert.upcoming([q], now: date(24), calendar: calendar)
        q.paymentDue = PaymentDue(date: date(26), minute: 720, now: date(24), calendar: calendar)
        let both = PaymentAlert.upcoming([openQuote(),q], now: date(24), calendar: calendar)
        XCTAssertEqual(both.count, 6)
        XCTAssertEqual(both.first?.fire, date(25,12))
        XCTAssertTrue(Set(both.prefix(3).map(\.id)).isDisjoint(with: original.map(\.id)))
        q.paymentDue = PaymentDue(date: date(26), minute: nil, now: date(24), calendar: calendar)
        XCTAssertNotNil(q.openDue)
        XCTAssertTrue(PaymentAlert.upcoming([q], now: date(24), calendar: calendar).isEmpty)
        q.paymentDue = nil
        XCTAssertNil(q.openDue)
    }

    func testCivilDaySurvivesZoneChangesAndSpringForward() {
        var other = calendar
        other.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        let march = calendar.date(from: DateComponents(year: 2026, month: 3, day: 9))!
        let due = PaymentDue(date: march, minute: 540, now: date(-300), calendar: calendar)
        let start = other.date(from: DateComponents(year: 2026, month: 3, day: 7, hour: 23))!
        XCTAssertEqual(due.daysLeft(at: start, calendar: other), 2)
        let fires = due.alerts(for: UUID(), after: start, calendar: other)
        XCTAssertEqual(fires.map { other.component(.day, from: $0.fire) }, [8,9,10])
        XCTAssertEqual(fires.map { other.component(.hour, from: $0.fire) }, [9,9,9])
    }
}
