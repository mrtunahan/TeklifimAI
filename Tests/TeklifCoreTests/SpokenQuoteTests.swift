import XCTest
@testable import TeklifCore

final class SpokenQuoteTests: XCTestCase {
    func testEachTradeHasUniqueServicesAndScopedHints() {
        for trade in Trade.allCases {
            var names = Set<String>()
            let hints = AppleSpeechPolicy.hints(for: trade)
            XCTAssertLessThanOrEqual(hints.count, 100)
            XCTAssertGreaterThanOrEqual(trade.services.count, 16)
            for service in trade.services {
                for phrase in [service.name] + service.aliases {
                    XCTAssertTrue(names.insert(Trade.normalized(phrase)).inserted, phrase)
                    XCTAssertEqual(trade.service(named: phrase)?.name, service.name)
                    XCTAssertTrue(hints.contains(phrase))
                }
            }
        }
        XCTAssertNil(Trade.cleaning.service(named: "v otomat"))
        XCTAssertFalse(AppleSpeechPolicy.hints(for: .cleaning).contains("PPRC boru"))
    }

    func testEverySpokenExample() {
        let prices: [Trade: Decimal] = [.electrical: 3000, .plumbing: 1300, .climate: 4800, .painting: 7200,
                                         .tiling: 10000, .carpentry: 1800, .cleaning: 3400]
        for trade in Trade.allCases {
            let parsed = QuoteParser.parse(trade.spokenExample, trade: trade)
            XCTAssertEqual(parsed.unparsed, [], trade.title)
            XCTAssertEqual(parsed.quote.totals?.total, prices[trade], "\(trade) \(parsed.quote.items)")
        }
        let quote = QuoteParser.parse(Trade.electrical.spokenExample, trade: .electrical).quote
        XCTAssertEqual(quote.customer, "Ayşe Hanım")
        XCTAssertEqual(quote.validDays, 7)
        XCTAssertEqual(quote.items.first?.name, "Kaçak akım rölesi")
    }

    func testEachTradeResolvesAliasWithSavedPrice() {
        let rows: [(Trade, String, String, String)] = [
            (.electrical, "V otomat", "adet", "iki otomatik sigorta takacağız"),
            (.plumbing, "PPRC boru", "m", "iki metre pe pe re ce boru döşeyelim"),
            (.climate, "Klima montajı", "adet", "iki klima kurulumu"),
            (.painting, "Tavan boyası", "m²", "iki metrekare tavan boyama"),
            (.tiling, "Derz dolgu", "m²", "iki metrekare derz dolgusu"),
            (.carpentry, "MDF levha", "adet", "iki adet me de fe levha"),
            (.cleaning, "İnşaat sonrası temizlik", "m²", "iki metrekare inşaat sonu temizliği")
        ]
        for (trade, name, unit, text) in rows {
            var book = PriceBook()
            XCTAssertTrue(book.save(SavedPrice(trade: trade, name: name, unit: unit, price: "320")))
            let result = QuoteParser.parse(text, trade: trade, prices: book)
            XCTAssertEqual(result.unparsed, [], text)
            XCTAssertEqual(result.quote.items.first?.name, name, text)
            XCTAssertEqual(result.quote.totals?.total, 640, text)
        }
    }

    func testTradeDimensionsAreSpecifications() {
        for (trade, text, name) in [
            (Trade.climate, "2 kilo R32 gaz dolumu kilosu bin lira", "R32 gaz dolumu"),
            (.climate, "2 kilo re dört yüz on a gaz dolumu kilosu 1000 TL", "R410A gaz dolumu"),
            (.tiling, "2 metrekare 60'a 60 fayans döşeme metrekaresi bin lira", "60x60 fayans döşeme"),
            (.carpentry, "2 adet 18 mm MDF levha tanesi 1000 lira", "18 mm MDF levha"),
            (.electrical, "iki tane 30 mA kaçak akım rölesi adedi bin TL", "30 mA kaçak akım rölesi"),
            (.plumbing, "iki adet doksan derece dirsek tanesi bin lira", "90 derece dirsek")
        ] {
            let parsed = QuoteParser.parse(text, trade: trade)
            XCTAssertEqual(parsed.quote.items.first?.name, name, text)
            XCTAssertEqual(parsed.quote.totals?.total, 2000, text)
        }
    }

    func testDiscountAndInclusiveOrExtraVAT() throws {
        let result = QuoteParser.parse("İşçilik on bin lira. Yüzde on indirim yap. Yüzde yirmi KDV ekle. İki hafta geçerli olsun.", trade: .painting)
        XCTAssertEqual(result.unparsed, [])
        XCTAssertEqual(result.quote.totals, Totals(net: 9000, tax: 1800, total: 10800))
        XCTAssertEqual(result.quote.validDays, 14)
        let fixed = QuoteParser.parse("Klima bakımı 3500 lira toplamdan 500 lira düş KDV yüzde yirmi dahil olsun", trade: .climate)
        XCTAssertEqual(fixed.unparsed, [])
        XCTAssertEqual(fixed.quote.totals, Totals(net: 2500, tax: 500, total: 3000))
        XCTAssertEqual(try JSONDecoder().decode(Quote.self, from: JSONEncoder().encode(fixed.quote)),fixed.quote)
        XCTAssertNil(QuoteParser.parse("işçilik 400 TL toplamdan 500 lira düş", trade: .cleaning).quote.totals)
        XCTAssertNil(QuoteParser.parse("işçilik 400 TL yüzde yüz indirim yap", trade: .cleaning).quote.totals)
    }

    func testClarificationsAndSpokenCorrections() {
        let correction = QuoteParser.parse("3 priz tanesi 500 lira. Yanlış söyledim, üç değil beş tane.", trade: .electrical)
        XCTAssertEqual(correction.quote.totals?.total, 2500)
        XCTAssertEqual(correction.unparsed, [])
        let mismatch = QuoteParser.parse("2 priz tanesi 500 lira. Yanlış söyledim, üç değil beş tane.", trade: .electrical)
        XCTAssertFalse(mismatch.unparsed.isEmpty)
        let unclear = QuoteParser.parse("3 priz 900 lira", trade: .electrical)
        XCTAssertEqual(unclear.quote.items.first?.pricing, .undecided)
        let vat = QuoteParser.parse("İşçilik 500 lira, KDV dahil olsun", trade: .plumbing).quote
        XCTAssertEqual(vat.vat, .included)
        XCTAssertNil(vat.totals)
    }

    func testNaturalTermsAndPriceMarkers() {
        let lump = QuoteParser.parse("Malzeme dahil on beş bine yaparız. İşçilik hariç olsun.", trade: .carpentry)
        XCTAssertEqual(lump.quote.totals?.total, 15000)
        XCTAssertTrue(lump.quote.note.contains("Malzeme dahil"))
        XCTAssertTrue(lump.quote.note.contains("İşçilik hariç"))
        let result = QuoteParser.parse("Ahmet Bey'e üç tane priz takacağız, tanesi 500'den. Bir de işçilik bin lira yaz.", trade: .electrical)
        XCTAssertEqual(result.quote.items.map(\.name), ["Priz","İşçilik"])
        XCTAssertEqual(result.quote.totals?.total, 2500)
        XCTAssertEqual(result.unparsed, [])
    }

    func testDictatedPausesAndPriceBeforeLabor() {
        let result = QuoteParser.parse("Ayşe Hanıma iki kaçak akım rölesi takacağız. Tanesi bin beş yüz lira. Üstüne 500 lira işçilik ekle.", trade: .electrical)
        XCTAssertEqual(result.quote.customer, "Ayşe Hanım")
        XCTAssertEqual(result.quote.items.map(\.name), ["Kaçak akım rölesi", "İşçilik"])
        XCTAssertEqual(result.quote.totals?.total, 3500)
        XCTAssertEqual(result.unparsed, [])
        XCTAssertEqual(QuoteParser.parse("4 priz pardon 5 priz tanesi 500 lira", trade: .electrical).quote.totals?.total, 2500)
        XCTAssertEqual(QuoteParser.parse("Malzemeler dahil 15 bin TL", trade: .carpentry).quote.totals?.total, 15000)
        let pipe = QuoteParser.parse("8 metre 20'lik PPRC boru metresi 100 lira", trade: .plumbing)
        XCTAssertEqual(pipe.quote.items.first?.name, "20’lik PPRC boru")
        XCTAssertEqual(pipe.quote.totals?.total, 800)
    }

    func testDiscountGuardrailsAndPriceOverrides() {
        let both = QuoteParser.parse("İşçilik bin lira. Yüzde on indirim yap. Toplamdan 250 lira düş.", trade: .tiling)
        XCTAssertNil(both.quote.discount)
        XCTAssertFalse(both.unparsed.isEmpty)
        var prices = PriceBook()
        prices.save(SavedPrice(trade: .electrical, name: "V otomat", price: "300"))
        let quoted = QuoteParser.parse("iki otomatik sigorta tanesi beş yüz lira", trade: .electrical, prices: prices)
        XCTAssertEqual(quoted.quote.totals?.total, 1000)
        let other = QuoteParser.parse("iki 25 amper otomatik sigorta", trade: .electrical, prices: prices)
        XCTAssertNil(other.quote.totals)
    }
}
