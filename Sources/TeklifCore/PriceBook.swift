import Foundation

struct SavedPrice: Identifiable, Codable, Equatable {
    var id = UUID()
    var trade: Trade
    var name = ""
    var unit = "adet"
    var price = ""

    var line: LineItem { LineItem(name: name, unit: unit, price: price) }
    var isValid: Bool { line.isValid && name.count <= 60 && LineItem.units.contains(unit) }
}

struct PriceBook: Codable, Equatable {
    private(set) var entries: [SavedPrice] = []

    func prices(for trade: Trade) -> [SavedPrice] {
        entries.filter { $0.trade == trade }.sorted {
            $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
    }

    /// Only a few short forms are interchangeable. Never use substring or
    /// approximate matching for prices (e.g. "priz" and "akıllı priz").
    static func key(_ name: String, trade: Trade) -> String {
        let text = name.lowercased(with: Locale(identifier: "tr_TR"))
            .split(whereSeparator: \.isWhitespace).joined(separator: " ")
        switch (trade, text) {
        case (.electrical, "priz değişimi"): return "priz"
        case (.electrical, "sigorta değişimi"): return "sigorta"
        case (.plumbing, "musluk değişimi"): return "musluk"
        default: return text
        }
    }

    func match(_ item: LineItem, trade: Trade) -> SavedPrice? {
        let key = Self.key(item.name, trade: trade)
        return entries.first {
            $0.trade == trade && $0.unit == item.unit &&
            Self.key($0.name, trade: trade) == key && $0.isValid
        }
    }

    /// Fill only an omitted rate. An explicit amount, including an invalid or
    /// ambiguous one, must be reviewed as spoken.
    func priced(_ item: LineItem, trade: Trade) -> LineItem {
        guard item.price.isEmpty, item.pricing == .unit, let entry = match(item, trade: trade) else { return item }
        var result = item
        result.price = entry.price
        return result
    }

    @discardableResult
    mutating func save(_ entry: SavedPrice) -> Bool {
        guard entry.isValid else { return false }
        if let existing = match(entry.line, trade: entry.trade), existing.id != entry.id { return false }
        var clean = entry
        clean.name = entry.name.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        clean.price = entry.price.trimmingCharacters(in: .whitespacesAndNewlines)
        entries.removeAll { $0.id == entry.id }
        entries.append(clean)
        return true
    }

    mutating func delete(_ id: UUID) { entries.removeAll { $0.id == id } }
}
