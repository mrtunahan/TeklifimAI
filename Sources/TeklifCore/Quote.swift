import Foundation

enum TL {
    /// Turkish grouping and decimal separators. Never accept a numeric prefix of bad input.
    static func read(_ input: String) -> Decimal? { parse(input, payment: false) }
    static func readPayment(_ input: String) -> Decimal? { parse(input, payment: true) }

    private static func parse(_ input: String, payment: Bool) -> Decimal? {
        var text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.utf8.count <= (payment ? 36 : 18) else { return nil }
        if text.range(of: #"^[1-9][0-9]{0,2}(\.[0-9]{3})+(,[0-9]{1,2})?$"#, options: .regularExpression) != nil {
            text = text.replacingOccurrences(of: ".", with: "")
        }
        let pattern = payment ? #"^[0-9]{1,24}([,.][0-9]{1,2})?$"# : #"^[0-9]{1,10}([,.][0-9]{1,2})?$"#
        guard text.range(of: pattern, options: .regularExpression) != nil else { return nil }
        return Decimal(string: text.replacingOccurrences(of: ",", with: "."), locale: Locale(identifier: "en_US_POSIX"))
    }

    static func round(_ amount: Decimal) -> Decimal {
        var value = amount
        var result = Decimal()
        NSDecimalRound(&result, &value, 2, .plain)
        return result
    }

    static func money(_ amount: Decimal) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "tr_TR")
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        return (formatter.string(from: amount as NSDecimalNumber) ?? "\(amount)") + " TL"
    }
}

enum PriceBasis: String, Codable {
    case unit, total, undecided
}

struct LineItem: Identifiable, Codable, Equatable {
    static let units = ["adet", "m", "m²", "saat", "gün", "iş", "kg", "litre", "takım"]
    var id = UUID()
    var name = ""
    var quantity = "1"
    var unit = "adet"
    var price = ""

    // Older archives contain unit prices and have no basis key.
    var basis: PriceBasis?
    var pricing: PriceBasis {
        get { basis ?? .unit }
        set { basis = newValue }
    }

    /// Never show a made-up unit rate for a lump sum that cannot be split exactly.
    var unitPrice: Decimal? {
        guard let value = TL.read(price), pricing != .undecided else { return nil }
        if pricing == .unit { return value }
        guard let count = TL.read(quantity), count > 0 else { return nil }
        let rate = TL.round(value / count)
        return rate * count == value ? rate : nil
    }

    var amount: Decimal? {
        guard let count = TL.read(quantity), count > 0, count <= 999_999,
              let rate = TL.read(price), rate > 0, rate < 10_000_000 else { return nil }
        switch pricing {
        case .unit: return TL.round(count * rate)
        case .total: return rate
        case .undecided: return nil
        }
    }

    var isValid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && (amount ?? 0) > 0
    }
}

enum VAT: String, Codable, CaseIterable, Identifiable {
    case unspecified, extra, included
    var id: String { rawValue }
    var title: String {
        switch self {
        case .unspecified: "Belirtilmedi"
        case .extra: "KDV ekle"
        case .included: "KDV dahil"
        }
    }
}

struct Totals: Equatable {
    let net: Decimal
    let tax: Decimal
    let total: Decimal
}

struct Discount: Codable, Equatable {
    enum Kind: String, Codable { case percent, fixed }
    var kind: Kind
    var value: String

    func amount(on subtotal: Decimal) -> Decimal? {
        guard let n = TL.read(value), n > 0 else { return nil }
        let deduction = kind == .percent ? TL.round(subtotal * n / 100) : n
        guard deduction > 0 && deduction < subtotal else { return nil }
        return deduction
    }

    var label: String { kind == .percent ? "İndirim %\(value)" : "İndirim" }
}

struct Quote: Identifiable, Codable, Equatable {
    var id = UUID()
    var date = Date()
    var trade: Trade
    var business = ""
    var contact = ""
    var customer = ""
    var items: [LineItem] = []
    var vat = VAT.unspecified
    var rate = 20
    var validDays = 15
    var note = ""
    var discount: Discount?
    // Older quotes predate tracking. Missing status also represents a fresh quote.
    var recordedPayments: [QuotePayment]?
    var paymentDue: PaymentDue?
    var recordedStatus: QuoteStatus?
    var status: QuoteStatus {
        get { recordedStatus ?? .pending }
        set { recordedStatus = newValue == .pending ? nil : newValue }
    }
    var design: QuoteDesign?
    var appearance: QuoteDesign {
        get { design ?? QuoteDesign() }
        set { design = newValue }
    }

    var reference: String { "TK-" + id.uuidString.prefix(8) }
    var title: String { customer.isEmpty ? trade.title : customer }
    var expiration: Date {
        Calendar(identifier: .gregorian).date(byAdding: .day, value: validDays, to: date) ?? date
    }

    var subtotal: Decimal { items.compactMap(\.amount).reduce(Decimal.zero, +) }

    var totals: Totals? {
        guard !items.isEmpty, items.allSatisfy(\.isValid),
              [1, 10, 20].contains(rate), (1...365).contains(validDays) else { return nil }
        var base = subtotal
        if let discount {
            guard let value = discount.amount(on: base) else { return nil }
            base -= value
        }
        switch vat {
        case .unspecified:
            return Totals(net: base, tax: 0, total: base)
        case .extra:
            let tax = TL.round(base * Decimal(rate) / 100)
            return Totals(net: base, tax: tax, total: base + tax)
        case .included:
            let net = TL.round(base * 100 / Decimal(100 + rate))
            return Totals(net: net, tax: base - net, total: base)
        }
    }

    func copyForNewCustomer() -> Self {
        var copy = self
        copy.id = UUID()
        copy.date = Date()
        copy.customer = ""
        copy.status = .pending
        copy.recordedPayments = nil
        copy.paymentDue = nil
        copy.note = ""
        copy.design = design?.unsigned
        return copy
    }
}
