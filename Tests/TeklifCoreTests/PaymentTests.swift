import Foundation
import XCTest
@testable import TeklifCore

final class PaymentTests: XCTestCase {
    private func quote(_ status: QuoteStatus = .approved) -> Quote {
        var q = Quote(trade: .climate, customer: "Ayşe", items: [LineItem(name: "Montaj", price: "1.000,05")])
        q.status = status
        q.discount = Discount(kind: .fixed, value: "100")
        q.vat = .extra
        return q // 900,05 + 180,01 = 1.080,06
    }

    private func payment(_ amount: Decimal, kind: QuotePayment.Kind = .partial) -> QuotePayment {
        QuotePayment(kind: kind, amount: amount, date: Date(), note: "Havale")
    }

    func testDepositMultiplePaymentsAndExactPayoff() throws {
        var q = quote()
        XCTAssertEqual(q.remaining, TL.read("1.080,06"))
        try q.recordPayment(payment(300, kind: .deposit))
        try q.recordPayment(payment(TL.read("400,05")!))
        XCTAssertEqual(q.remaining, TL.read("380,01"))
        try q.recordPayment(payment(q.remaining!))
        XCTAssertEqual(q.remaining, 0)
        XCTAssertEqual(q.collected, q.totals?.total)
        XCTAssertEqual(q.payments.count, 3)
        XCTAssertThrowsError(try q.recordPayment(payment(TL.read("0,01")!)))
        XCTAssertEqual(q.status, .approved)
    }

    func testPendingAndRejectedQuotesCannotAcceptPayments() {
        for state in [QuoteStatus.pending, .rejected] {
            var q = quote(state)
            XCTAssertThrowsError(try q.recordPayment(payment(50))) { XCTAssertEqual($0 as? PaymentError, .notApproved) }
            XCTAssertTrue(q.payments.isEmpty)
        }
    }

    func testInvalidDuplicateFutureAndExcessEntriesAreAtomic() throws {
        var q = quote()
        let paid = payment(100)
        try q.recordPayment(paid)
        let saved = q
        var future = payment(1)
        future.date = Date().addingTimeInterval(172800)
        for entry in [paid, payment(0), payment(-10), payment(Decimal(string: "0.005")!), payment(TL.read("980,07")!), future] {
            XCTAssertThrowsError(try q.recordPayment(entry))
            XCTAssertEqual(q, saved)
        }
    }

    func testCorrectionAndRemovalByStableID() throws {
        var q = quote()
        var first = payment(340, kind: .deposit)
        let other = payment(340)
        try q.recordPayment(first)
        try q.recordPayment(other)
        first.amount = 750
        XCTAssertThrowsError(try q.recordPayment(first, editing: true))
        first.amount = 600
        first.note = "Düzeltme"
        try q.recordPayment(first, editing: true)
        XCTAssertEqual(q.collected, 940)
        XCTAssertEqual(q.payments.count, 2)
        XCTAssertEqual(q.payments.last, first)
        try q.removePayment(first.id)
        XCTAssertThrowsError(try q.recordPayment(first, editing: true))
        XCTAssertThrowsError(try q.removePayment(first.id))
        XCTAssertEqual(q.payments, [other])
        try q.removePayment(other.id)
        XCTAssertNil(q.recordedPayments)
        XCTAssertEqual(q.collected, 0)
    }

    func testLegacyArchiveAndCopyDoNotInheritPayments() throws {
        var q = quote()
        let old = try JSONEncoder().encode(q)
        XCTAssertFalse(String(decoding: old, as: UTF8.self).contains("recordedPayments"))
        q = try JSONDecoder().decode(Quote.self, from: old)
        XCTAssertTrue(q.payments.isEmpty)
        q.design = QuoteDesign(logo: Data([1]), signature: Data([2]))
        try q.recordPayment(payment(TL.read("875,06")!, kind: .deposit))
        let restored = try JSONDecoder().decode(Quote.self, from: JSONEncoder().encode(q))
        XCTAssertEqual(restored, q)
        XCTAssertEqual(restored.remaining, 205)
        XCTAssertTrue(q.copyForNewCustomer().payments.isEmpty)
        XCTAssertNil(q.copyForNewCustomer().appearance.signature)
    }

    func testQuoteChangesAndSummaryKeepPaymentsSeparateFromSales() throws {
        var q = quote()
        try q.recordPayment(payment(800))
        let all = [q, quote(), quote(.pending), quote(.rejected)]
        let summary = CollectionSummary(all)
        XCTAssertEqual(summary.quotes.count, 2)
        XCTAssertEqual(summary.collected, 800)
        XCTAssertEqual(summary.remaining, TL.read("1.360,12"))
        XCTAssertEqual(MonthlyReport(all)[.approved].amount, summary.total)
        q.status = .rejected
        XCTAssertEqual(q.paymentConflict, .hasPayments)
        q.status = .approved
        q.items[0].price = "550"
        XCTAssertEqual(q.paymentConflict, .invalidTotal)
        q.items[0].price = "1500"
        XCTAssertNil(q.paymentConflict)
        XCTAssertEqual(q.remaining, 880)
    }

    func testPaymentAmountParsing() {
        XCTAssertEqual(TL.readPayment(" 1.250,75 "), TL.read("1250.75"))
        XCTAssertEqual(TL.readPayment("250,5"), Decimal(string: "250.50"))
        XCTAssertEqual(TL.readPayment("12.000.000.000,25"), Decimal(string: "12000000000.25"))
        for input in ["", "100 TL", "-3", "2,005", "1.23.45", "NaN", "2e3"] {
            XCTAssertNil(TL.readPayment(input))
        }
    }
}
