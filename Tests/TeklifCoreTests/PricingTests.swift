import XCTest
@testable import TeklifCore

final class PricingTests: XCTestCase {
    private func parse(_ text: String) -> ParsedQuote {
        QuoteParser.parse(text, trade: .electrical)
    }

    func testCapacityIsNotQuantity() {
        for text in ["12 bin BTU klima montajı 3500 lira", "12.000BTU klima montajı 3.500₺",
                     "on iki bin BTU klima montajı üç bin beş yüz lira"] {
            let result = parse(text)
            XCTAssertEqual(result.quote.items.first?.quantity, "1", text)
            XCTAssertEqual(result.quote.items.first?.name, "12000 BTU klima montajı", text)
            XCTAssertEqual(result.quote.totals?.total, 3500, text)
        }
    }

    func testTechnicalValuesWithAndWithoutExplicitQuantity() {
        for (text, name, quantity, total) in [
            ("25 amper sigorta değişimi 400 lira", "25 amper sigorta değişimi", "1", 400),
            ("2 adet 25A sigorta tanesi 400 TL", "25 A sigorta", "2", 800),
            ("2 tane 12 bin BTU klima montajı tanesi 3500 TL", "12000 BTU klima montajı", "2", 7000),
            ("20 metre 3x2,5 kablo metresi 80 TL", "3x2,5 kablo", "20", 1600),
            ("2,5 mm² kablo 150 lira", "2,5 mm² kablo", "1", 150),
            ("220 volt röle 250 TL", "220 volt röle", "1", 250)
        ] {
            let result = parse(text)
            XCTAssertEqual(result.quote.items.first?.name, name, text)
            XCTAssertEqual(result.quote.items.first?.quantity, quantity, text)
            XCTAssertEqual(result.quote.totals?.total, Decimal(total), text)
        }
    }

    func testTotalPriceIsNeverMultiplied() {
        XCTAssertEqual(parse("3 adet priz tanesi 900 lira").quote.totals?.total, 2700)
        XCTAssertEqual(parse("3 adet priz toplam 900 lira").quote.totals?.total, 900)
        XCTAssertEqual(parse("3 priz, toplam 1000 lira yüzde 20 KDV ekle").quote.totals?.total, 1200)
        XCTAssertNil(parse("3 adet priz 900 lira").quote.totals)
        XCTAssertNil(parse("3 adet priz tanesi toplam 900 TL").quote.totals)
    }

    func testUnpunctuatedList() {
        for text in ["4 priz, 2 sigorta ve 30 metre kablo", "dört priz iki sigorta otuz metre kablo"] {
            let result = parse(text)
            XCTAssertEqual(result.quote.items.map(\.quantity), ["4", "2", "30"])
            XCTAssertEqual(result.quote.items.map(\.name), ["Priz","Sigorta","Kablo"])
            XCTAssertEqual(result.quote.items.map(\.unit), ["adet","adet","m"])
            XCTAssertNil(result.quote.totals)
        }
    }

    func testSpokenCableSizesStayInName() {
        for input in ["yirmi metre üç çarpı iki buçuk milimetrekare kablo metresi seksen lira",
                      "20 metre 3 × 2,5 mm² kablo metresi 80 TL",
                      "20 metre 3x2,5mm2 kablo metresi 80 TL"] {
            let result = parse(input)
            XCTAssertEqual(result.unparsed, [], input)
            XCTAssertEqual(result.quote.items.first?.name, "3x2,5 mm² kablo", input)
            XCTAssertEqual(result.quote.totals?.total, 1600, input)
        }
        XCTAssertEqual(parse("2,5 milimetrekare kablo 30 metre metresi 80 lira").quote.totals?.total, 2400)
        XCTAssertEqual(parse("25 amperlik sigorta değişimi 400 lira").quote.totals?.total, 400)
    }

    func testSpokenLiraAndKurus() {
        let result = parse("İşçilik beş yüz lira elli kuruş. İki buçuk metre kablo metresi on lira beş kuruş.")
        XCTAssertEqual(result.unparsed, [])
        XCTAssertEqual(result.quote.items.map(\.price), ["500,50", "10,05"])
        XCTAssertEqual(result.quote.totals?.total, Decimal(52563) / 100)
    }

    func testNaturalPriceMarkers() {
        XCTAssertNil(parse("3 adet priz fiyatı 900 lira").quote.totals)
        XCTAssertEqual(parse("3 adet priz birim fiyatı 900 lira").quote.totals?.total, 2700)
        XCTAssertEqual(parse("3 adet priz toplam fiyatı 900 lira").quote.totals?.total, 900)
        XCTAssertEqual(parse("3 priz 500 liradan, işçilik 300 TL").quote.totals?.total, 1800)
        XCTAssertEqual(parse("12 binlik klima montajı 3500 TL").quote.totals?.total, 3500)
    }
}
