import XCTest
@testable import TeklifCore

final class QuoteTests: XCTestCase {
    func testEveryTradeHasUsableExamplesAndUniqueTemplates() {
        let totals: [Trade: Decimal] = [.electrical: 4650, .plumbing: 2700, .climate: 4800,
                                        .painting: 9600, .tiling: 12500, .carpentry: 1800, .cleaning: 2000]
        XCTAssertEqual(Trade.allCases.count, 7)
        for trade in Trade.allCases {
            XCTAssertGreaterThanOrEqual(trade.services.count, 4)
            XCTAssertEqual(Set(trade.services.map(\.id)).count, trade.services.count)
            XCTAssertTrue(trade.services.allSatisfy { LineItem.units.contains($0.unit) })
            let result = QuoteParser.parse(trade.example, trade: trade)
            XCTAssertEqual(result.unparsed, [], "\(trade)")
            XCTAssertEqual(result.quote.totals?.total, totals[trade], "\(trade)")
        }
    }

    func testOriginalDictation() {
        let text = "Ahmet Bey’e 3 tane priz değişimi tanesi 350 lira, 20 metre kablo metresi 80 lira, işçilik 2.000 lira. Yüzde 20 KDV ekle. Teklif 15 gün geçerli."
        let result = QuoteParser.parse(text, trade: .electrical)
        XCTAssertEqual(result.quote.customer, "Ahmet Bey")
        XCTAssertEqual(result.quote.items.map(\.name), ["Priz değişimi", "Kablo", "İşçilik"])
        XCTAssertEqual(result.quote.items.map(\.unit), ["adet", "m", "iş"])
        XCTAssertEqual(result.quote.totals, Totals(net: 4650, tax: 930, total: 5580))
        XCTAssertEqual(result.unparsed, [])
    }

    func testSpokenAmountsWithoutPunctuation() {
        let text = "üç adet priz değişimi tanesi üç yüz elli lira ve işçilik iki bin lira yüzde on KDV ekle otuz gün geçerli"
        let result = QuoteParser.parse(text, trade: .electrical)
        XCTAssertEqual(result.quote.totals, Totals(net: 3050, tax: 305, total: 3355))
        XCTAssertEqual(result.quote.validDays, 30)
        XCTAssertEqual(result.unparsed, [])
    }

    func testDecimalAndAttachedUnit() {
        let result = QuoteParser.parse("2,5m² fayans metrekaresi 1.200,50TL", trade: .tiling)
        XCTAssertEqual(result.quote.items.first?.unit, "m²")
        XCTAssertEqual(result.quote.totals?.total, 3001.25)
    }

    func testMissingPriceStopsPreview() {
        let quote = QuoteParser.parse("2 adet musluk, işçilik 500 TL", trade: .plumbing).quote
        XCTAssertEqual(quote.items.first?.price, "")
        XCTAssertNil(quote.totals)
    }

    func testUnclearInstructionsAreFlagged() {
        let result = QuoteParser.parse("Montaj 800 TL, %18 KDV ekle, %10 indirim, 2 adet priz toplam 400 lira", trade: .electrical)
        XCTAssertEqual(result.quote.vat, .unspecified)
        XCTAssertEqual(result.quote.items.count, 2)
        XCTAssertEqual(result.quote.totals?.total, 1200)
        XCTAssertEqual(result.unparsed.count, 2)
    }

    func testInclusiveVAT() {
        let result = QuoteParser.parse("Klima bakımı 1.200 TL KDV %20 dahil", trade: .climate)
        XCTAssertEqual(result.quote.vat, .included)
        XCTAssertEqual(result.quote.totals, Totals(net: 1000, tax: 200, total: 1200))
    }

    func testInputValidation() {
        XCTAssertEqual(TL.read("1.234.567,89"), Decimal(123456789) / 100)
        XCTAssertEqual(TL.read("1.000"), 1000)
        XCTAssertEqual(TL.read("2.5"), 2.5)
        XCTAssertEqual(TL.read("0,03"), 0.03)
        for invalid in ["", "-10", "100 TL", "12,345", "1.2.3", "NaN", "5e7", "3..1", "0,5.1", "0.125"] {
            XCTAssertNil(TL.read(invalid))
        }
        XCTAssertNil(Quote(trade: .plumbing).totals)
        XCTAssertFalse(LineItem(name: " ", price: "250").isValid)
        XCTAssertFalse(LineItem(name: "İş", quantity: "0", price: "3").isValid)
    }

    func testRounding() {
        let item = LineItem(name: "Kablo", quantity: "1,50", unit: "m", price: "0,05")
        let quote = Quote(trade: .electrical, items: [item], vat: .extra)
        XCTAssertEqual(quote.totals, Totals(net: 0.08, tax: 0.02, total: 0.10))
        XCTAssertEqual(TL.money(1234.5), "1.234,50 TL")
    }

    func testSaveAndReuse() throws {
        var quote = QuoteParser.parse(Trade.climate.example, trade: .climate).quote
        quote.customer = "Deneme"
        quote.note = "Müşteriye özel ödeme bilgisi"
        let saved = try JSONDecoder().decode(Quote.self, from: JSONEncoder().encode(quote))
        XCTAssertEqual(saved, quote)
        let copy = saved.copyForNewCustomer()
        XCTAssertNotEqual(copy.id, quote.id)
        XCTAssertEqual(copy.customer, "")
        XCTAssertEqual(copy.note, "")
        XCTAssertEqual(copy.totals, quote.totals)
    }
}
