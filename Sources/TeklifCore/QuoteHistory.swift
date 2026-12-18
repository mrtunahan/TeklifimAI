import Foundation

enum QuoteStatus: String, Codable, CaseIterable, Identifiable {
    case pending, approved, rejected
    var id: Self { self }
    var title: String {
        switch self {
        case .pending: "Beklemede"
        case .approved: "Onaylandı"
        case .rejected: "Reddedildi"
        }
    }
}

struct CustomerHistory: Identifiable {
    let id: String
    let name: String
    let quotes: [Quote]

    var title: String { name.isEmpty ? "Müşteri belirtilmedi" : name }
    var pendingCount: Int { quotes.filter { $0.status == .pending }.count }

    static func clean(_ name: String) -> String {
        name.precomposedStringWithCanonicalMapping.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    // Ignore spelling case and whitespace, but don't merge different Turkish letters.
    static func key(_ name: String) -> String {
        clean(name).lowercased(with: Locale(identifier: "tr_TR"))
    }

    static func groups(_ quotes: [Quote]) -> [Self] {
        let grouped = Dictionary(grouping: quotes) { key($0.customer) }
        return grouped.map { id, group in
            let ordered = group.sorted { $0.date > $1.date }
            return Self(id: id, name: clean(ordered.first?.customer ?? ""), quotes: ordered)
        }.sorted { lhs, rhs in
            let left = lhs.quotes.first?.date ?? .distantPast
            let right = rhs.quotes.first?.date ?? .distantPast
            return left == right ? lhs.id < rhs.id : left > right
        }
    }

    static func matching(_ quotes: [Quote], search: String = "", status: QuoteStatus? = nil) -> [Quote] {
        let needle = key(search)
        return quotes.filter { quote in
            guard status == nil || quote.status == status else { return false }
            guard !needle.isEmpty else { return true }
            let customer = clean(quote.customer)
            let fields = [customer.isEmpty ? "Müşteri belirtilmedi" : customer,
                          quote.trade.title, quote.reference] + quote.items.map(\.name)
            return fields.contains { key($0).contains(needle) }
        }.sorted { $0.date > $1.date }
    }
}
