import XCTest
@testable import TeklifCore

final class QuoteLayoutTests: XCTestCase {
    func testLegacyQuotesAndArtworkRoundTrip() throws {
        var quote = QuoteParser.parse(Trade.electrical.example, trade: .electrical).quote
        let unbranded = try JSONEncoder().encode(quote)
        XCTAssertFalse(String(decoding: unbranded, as: UTF8.self).contains("\"design\""))
        XCTAssertEqual(try JSONDecoder().decode(Quote.self, from: unbranded).appearance.template, .modern)
        let design = QuoteDesign(template: .classic, logo: Data([1, 2]), signature: Data([3, 4]))
        quote.appearance = design
        let archived = try JSONDecoder().decode(Quote.self, from: JSONEncoder().encode(quote))
        XCTAssertEqual(archived.appearance, design)
        let next = archived.copyForNewCustomer()
        XCTAssertEqual(next.appearance, design.unsigned)
        XCTAssertNil(next.appearance.signature)
        XCTAssertEqual(next.appearance.logo, design.logo)
        XCTAssertEqual(next.totals, archived.totals)
    }

    func testEveryItemAppearsOnceAndTotalsNeverCoverSignature() {
        for template in QuoteTemplate.allCases {
            let plan = QuoteLayout(template)
            for signed in [true, false] {
                for count in 1...120 {
                    let pages = plan.slices(count: count, signed: signed)
                    XCTAssertEqual(pages.flatMap { Array($0) }, Array(0..<count))
                    XCTAssertTrue(pages.allSatisfy { !$0.isEmpty && $0.count <= plan.pageLimit })
                    let summaryY = plan.rowY + plan.rowHeight * (pages.last?.count ?? 0) + plan.gap
                    let bottom = (plan.notes + plan.discounted).map { $0.y + $0.height }.max()!
                    XCTAssertLessThan(Double(summaryY) + bottom, signed ? Double(plan.signatureY) : 780)
                }
            }
        }
    }

    func testStylesDifferAndArtworkStaysInsideA4() throws {
        XCTAssertEqual(QuoteTemplate.allCases.count, 3)
        XCTAssertEqual(Set(QuoteTemplate.allCases.map { QuoteLayout($0).accent }).count, 3)
        for style in QuoteTemplate.allCases {
            let layout = QuoteLayout(style)
            XCTAssertFalse(layout.header.contains { $0.kind == "image" })
            XCTAssertEqual(layout.logoHeader.filter { $0.kind == "image" }.count, 1)
            XCTAssertEqual(layout.signature.filter { $0.kind == "image" }.count, 1)
            for block in layout.header + layout.logoHeader + layout.signature + layout.footer {
                XCTAssertLessThanOrEqual(block.x + block.width, 595)
                XCTAssertLessThanOrEqual(block.y + block.height, 842)
            }
            XCTAssertNoThrow(try JSONEncoder().encode(layout))
        }
    }
}
