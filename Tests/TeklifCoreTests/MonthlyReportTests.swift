import Foundation
import XCTest
@testable import TeklifCore

final class MonthlyReportTests: XCTestCase {
    private let istanbul = TimeZone(secondsFromGMT: 3 * 3600)!
    private let utc = TimeZone(secondsFromGMT: 0)!
    private let january = "2026-01-14T06:00:00Z"

    private func date(_ value: String) -> Date { ISO8601DateFormatter().date(from: value)! }

    private func quote(_ state: QuoteStatus, _ price: String, _ when: String? = nil) -> Quote {
        var q = Quote(date: date(when ?? january), trade: .plumbing, items: [LineItem(name: "Vana", price: price)])
        q.status = state
        return q
    }

    func testTotalsUseRoundedDiscountedFinalAmountAndDoNotDoubleCountIncludedVAT() {
        var approved = quote(.approved, "100,05")
        approved.discount = Discount(kind: .percent, value: "10")
        approved.vat = .extra
        var pending = quote(.pending, "60,01")
        pending.vat = .included
        let rejected = quote(.rejected, "82,27")
        let report = MonthlyReport([pending, approved, rejected])
        XCTAssertEqual(report.total.count, 3)
        XCTAssertEqual(report.total.amount, TL.read("250,33"))
        XCTAssertEqual(report[.approved].amount, TL.read("108,05"))
        XCTAssertEqual(report[.pending].amount, TL.read("60,01"))
        XCTAssertEqual(report[.rejected].amount, TL.read("82,27"))
        XCTAssertEqual(report.approvalPercent, 33.3)
        XCTAssertEqual(QuoteStatus.allCases.map { report[$0].count }, [1, 1, 1])
    }

    func testNewYearBoundaryUsesLocalMonthRatherThanUTCOrExpiration() {
        let before = quote(.approved, "500", "2025-12-31T20:59:59Z")
        let start = quote(.rejected, "100", "2025-12-31T21:00:00Z")
        let end = quote(.pending, "300", "2026-01-31T21:00:00Z")
        let jan = ReportMonth(date(january), timeZone: istanbul)
        let book = QuoteReports([end, start, before], timeZone: istanbul)
        XCTAssertEqual(book.months, [jan.adding(1), jan, jan.adding(-1)])
        XCTAssertEqual(book[jan].quotes, [start])
        XCTAssertEqual(book[jan.adding(-1)].total.amount, 500)
        XCTAssertEqual(book[jan.adding(1)].total.amount, 300)
        XCTAssertEqual(QuoteReports([start], timeZone: utc)[jan].total.count, 0)
    }

    func testApprovalIsCountBasedWithPendingAndRecomputedOnChanges() {
        var decision = quote(.pending, "9900")
        let won = quote(.approved, "50")
        let lost = quote(.rejected, "50")
        let original = MonthlyReport([decision, won, lost])
        XCTAssertEqual(original.approvalPercent, 33.3)
        decision.status = .approved
        let updated = MonthlyReport([decision, won, lost])
        XCTAssertEqual(updated.approvalPercent, 66.7)
        XCTAssertEqual(updated.total.amount, original.total.amount)
        XCTAssertEqual(updated[.pending].count, 0)
        XCTAssertEqual(updated[.approved].amount, 9950)
        XCTAssertEqual(MonthlyReport([won]).approvalPercent, 100)
        XCTAssertEqual(MonthlyReport([lost]).approvalPercent, 0)
    }

    func testEmptyMonthUnknownTotalsAndLegacyStatus() {
        let month = ReportMonth(date(january))
        let empty = QuoteReports([])[month]
        XCTAssertNil(empty.approvalPercent)
        XCTAssertEqual(empty.total.amount, 0)
        let legacy = Quote(trade: .electrical)
        let report = MonthlyReport([legacy, quote(.approved, "250")])
        XCTAssertEqual(report[.pending].count, 1)
        XCTAssertEqual(report.total.missing, 1)
        XCTAssertEqual(report.total.amount, 250)
        XCTAssertEqual(report.approvalPercent, 50)
    }

    func testSixMonthsSpanMissingMonthsLeapDayAndYearChanges() {
        let leapDay = quote(.pending, "70", "2024-02-29T12:00:00Z")
        let book = QuoteReports([leapDay], timeZone: utc)
        let feb = ReportMonth(leapDay.date, timeZone: utc)
        let months = book.sixMonths(including: feb, current: feb.adding(10))
        XCTAssertEqual(months.map(\.month), [9, 10, 11, 12, 1, 2])
        XCTAssertEqual(months.first?.year, 2023)
        XCTAssertEqual(months.map { book[$0].total.amount }, [0, 0, 0, 0, 0, 70])
        XCTAssertEqual(book.sixMonths(including: feb, current: feb.adding(2)).last, feb.adding(2))
    }
}
