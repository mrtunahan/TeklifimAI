import XCTest
@testable import TeklifCore

final class AppleSpeechTests: XCTestCase {
    func testTurkishSpeechPrefersDeviceEvenInAutomaticMode() {
        XCTAssertEqual(AppleSpeechPolicy.localeIdentifier, "tr-TR")
        XCTAssertEqual(AppleSpeechPolicy.route(supportsOnDevice: true, deviceOnly: false), .device)
        XCTAssertEqual(AppleSpeechPolicy.route(supportsOnDevice: true, deviceOnly: true), .device)
    }

    func testDeviceOnlyNeverRoutesToAppleServers() {
        XCTAssertNil(AppleSpeechPolicy.route(supportsOnDevice: false, deviceOnly: true))
        XCTAssertEqual(AppleSpeechPolicy.route(supportsOnDevice: false, deviceOnly: false), .appleService)
    }

    func testTradeHintsIncludeServicesAndCommonWords() {
        for trade in Trade.allCases {
            let hints = AppleSpeechPolicy.hints(for: trade)
            XCTAssertTrue(hints.contains("KDV"))
            XCTAssertTrue(hints.contains("işçilik"))
            XCTAssertTrue(trade.services.allSatisfy { hints.contains($0.name) })
            XCTAssertEqual(hints.count, Set(hints).count)
        }
        XCTAssertFalse(AppleSpeechPolicy.hints(for: .cleaning).contains("Priz değişimi"))
    }

    func testDictatedPunctuationAndCurrencySigns() {
        let input = "3 adet priz değişimi, tanesi ₺350 ve 20 metre kablo, metresi 80₺ işçilik, 2.000 TL. %20 K.D.V. ekle."
        let result = QuoteParser.parse(input, trade: .electrical)
        XCTAssertEqual(result.unparsed, [])
        XCTAssertEqual(result.quote.items.map(\.name), ["Priz değişimi", "Kablo", "İşçilik"])
        XCTAssertEqual(result.quote.totals, Totals(net: 4650, tax: 930, total: 5580))
    }

    func testDictatedKurusAndDecimalCommas() {
        let input = "İşçilik 50 lira 5 kuruş. 2,5 metre kablo metresi 10 lira 50 kuruş."
        let result = QuoteParser.parse(input, trade: .electrical)
        XCTAssertEqual(result.unparsed, [])
        XCTAssertEqual(result.quote.items.map(\.price), ["50,05", "10,50"])
        XCTAssertEqual(result.quote.totals?.total, Decimal(7630) / 100)
    }
}
