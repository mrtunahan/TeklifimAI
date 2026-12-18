import XCTest
@testable import TeklifCore

final class QuoteHistoryTests: XCTestCase {
    private func quote(_ name: String, _ time: TimeInterval, _ status: QuoteStatus = .pending) -> Quote {
        var quote = Quote(trade: .electrical, customer: name, items: [LineItem(name: "Priz", price: "1250")])
        quote.date = Date(timeIntervalSince1970: time)
        quote.status = status
        return quote
    }

    func testLegacyQuoteHasNoStatusAndDefaultsToPending() throws {
        let original = quote("Ayşe", 0)
        let data = try JSONEncoder().encode(original)
        XCTAssertFalse(String(decoding: data, as: UTF8.self).contains("recordedStatus"))
        let legacy = try JSONDecoder().decode(Quote.self, from: data)
        XCTAssertEqual(legacy.status, .pending)
        XCTAssertEqual(legacy, original)
    }

    func testStatusPersistsWithPriceDesignAndSignatureUnchanged() throws {
        var original = quote("Mert", 123)
        original.design = QuoteDesign(template: .classic, logo: Data([0, 1]), signature: Data([2]))
        original.vat = .extra
        original.discount = Discount(kind: .fixed, value: "250")
        var edited = original
        for status in [QuoteStatus.approved, .rejected, .pending] {
            edited.status = status
            edited = try JSONDecoder().decode(Quote.self, from: JSONEncoder().encode(edited))
            XCTAssertEqual(edited.status, status)
            XCTAssertEqual(edited.id, original.id)
            XCTAssertEqual(edited.date, original.date)
            XCTAssertEqual(edited.totals?.total, 1200)
            XCTAssertEqual(edited.design, original.design)
        }
        XCTAssertEqual(edited, original)
    }

    func testGroupsByNameWithTurkishCaseAndWhitespaceInDateOrder() {
        let earlier = quote("  İPEK   IŞIK ", 3, .approved)
        let latest = quote("İpek Işık", 8)
        let next = quote("İpek İşık", 7, .rejected)
        let blank = quote("   ", 0)
        let groups = CustomerHistory.groups([earlier, blank, next, latest, quote("", 1)])
        XCTAssertEqual(groups.map(\.title), ["İpek Işık", "İpek İşık", "Müşteri belirtilmedi"])
        XCTAssertEqual(groups.map { $0.quotes.count }, [2, 1, 2])
        XCTAssertEqual(groups[0].quotes.map(\.id), [latest.id, earlier.id])
        XCTAssertEqual(groups[0].pendingCount, 1)
        XCTAssertEqual(groups.last?.id, "")
    }

    func testSearchCombinedWithStatusAndCustomerChanges() {
        let first = quote("Şule İnce", 1, .approved)
        var second = quote("ŞULE İNCE", 2, .rejected)
        let list = [first, second, quote("Deniz", 4)]
        XCTAssertEqual(CustomerHistory.matching(list, search: "şule  ince", status: .rejected), [second])
        XCTAssertEqual(CustomerHistory.matching(list, search: "PRİZ", status: .approved), [first])
        XCTAssertEqual(CustomerHistory.matching(list, search: first.reference), [first])
        XCTAssertEqual(CustomerHistory.matching(list, search: "elektrik").count, 3)
        XCTAssertTrue(CustomerHistory.matching(list, search: "Şule", status: .pending).isEmpty)
        second.customer = "Berk"
        XCTAssertEqual(CustomerHistory.groups([first, second]).count, 2)
    }

    func testCopyCannotInheritApprovalOrRejection() {
        for status in QuoteStatus.allCases {
            let original = quote("Müşteri", 15, status)
            let copy = original.copyForNewCustomer()
            XCTAssertNotEqual(copy.id, original.id)
            XCTAssertEqual(copy.status, .pending)
            XCTAssertEqual(copy.customer, "")
            XCTAssertEqual(original.status, status)
        }
    }
}
