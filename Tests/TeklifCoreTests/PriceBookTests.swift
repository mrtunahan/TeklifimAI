import XCTest
@testable import TeklifCore

final class PriceBookTests: XCTestCase {
    private var book: PriceBook {
        var prices = PriceBook()
        prices.save(SavedPrice(trade: .electrical, name: "Priz değişimi", price: "350"))
        prices.save(SavedPrice(trade: .electrical, name: "Sigorta değişimi", price: "450"))
        prices.save(SavedPrice(trade: .electrical, name: "Kablo", unit: "m", price: "80"))
        return prices
    }

    func testRoundTripAndSpokenShortcuts() throws {
        let saved = try JSONDecoder().decode(PriceBook.self, from: JSONEncoder().encode(book))
        let result = QuoteParser.parse("Mehmet Bey'e dört priz iki sigorta otuz metre kablo",
                                       trade: .electrical, prices: saved)
        XCTAssertTrue(result.unparsed.isEmpty)
        XCTAssertEqual(result.quote.customer, "Mehmet Bey")
        XCTAssertEqual(result.quote.totals?.total, 4700)
        XCTAssertEqual(result.quote.items.map(\.price), ["350", "450", "80"])
    }

    func testExplicitPricesAndAmbiguityWinOverSavedPrices() {
        for (text, expected) in [("3 priz tanesi 850 TL", 2550), ("3 priz toplam 900 TL", 900),
                                 ("3 priz 900 TL", nil), ("3 priz tanesi 0 lira", nil)] as [(String, Decimal?)] {
            let parsed = QuoteParser.parse(text, trade: .electrical, prices: book)
            XCTAssertEqual(parsed.quote.totals?.total, expected)
        }
    }

    func testNoCrossTradeUnitOrSubstringMatches() {
        XCTAssertNil(book.match(LineItem(name: "Akıllı priz"), trade: .electrical))
        XCTAssertNil(book.match(LineItem(name: "Priz"), trade: .climate))
        XCTAssertNil(book.match(LineItem(name: "Kablo"), trade: .electrical))
        XCTAssertEqual(book.match(LineItem(name: " PRİZ   DEĞİŞİMİ "), trade: .electrical)?.price, "350")
        XCTAssertNil(QuoteParser.parse("1 adet kablo", trade: .electrical, prices: book).quote.totals)
    }

    func testEditDeleteAndHistoricalPrice() throws {
        var prices = book
        var entry = try XCTUnwrap(prices.entries.first)
        let old = prices.priced(LineItem(name: "Priz"), trade: .electrical)
        entry.price = "480,50"
        XCTAssertTrue(prices.save(entry))
        XCTAssertEqual(prices.entries.count, 3)
        XCTAssertEqual(prices.priced(LineItem(name: "Priz"), trade: .electrical).price, "480,50")
        XCTAssertEqual(old.price, "350")
        prices.delete(entry.id)
        XCTAssertTrue(prices.priced(LineItem(name: "Priz"), trade: .electrical).price.isEmpty)
    }

    func testInvalidPricesAndDuplicates() {
        var prices = book
        XCTAssertFalse(prices.save(SavedPrice(trade: .electrical, name: "priz", price: "50")))
        XCTAssertTrue(prices.save(SavedPrice(trade: .plumbing, name: "Priz", price: "50")))
        for price in ["", "0", "-12", "12,345", "10000000"] {
            XCTAssertFalse(prices.save(SavedPrice(trade: .electrical, name: "Montaj", price: price)))
        }
        XCTAssertFalse(prices.save(SavedPrice(trade: .electrical, name: "  ", price: "500")))
    }

    func testLegacyArchiveAndNonDivisibleTotals() throws {
        let legacy = LineItem(name: "Priz", quantity: "3", price: "1000")
        let data = try JSONEncoder().encode(legacy)
        XCTAssertFalse(String(decoding: data, as: UTF8.self).contains("basis"))
        var row = try JSONDecoder().decode(LineItem.self, from: data)
        XCTAssertEqual(row.amount, 3000)
        row.pricing = .undecided
        XCTAssertNil(row.amount)
        row.pricing = .total
        XCTAssertEqual(row.amount, 1000)
        XCTAssertNil(row.unitPrice)
        row.price = "900"
        XCTAssertEqual(row.unitPrice, 300)
        XCTAssertEqual(try JSONDecoder().decode(LineItem.self, from: JSONEncoder().encode(row)).amount, 900)
    }
}
