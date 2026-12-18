import Foundation

struct ParsedQuote {
    var quote: Quote
    var unparsed: [String] = []
}

/// Parser for the short, price-per-unit phrases shown in the UI. The source stays
/// visible during review. Uncertain fragments are never silently priced.
enum QuoteParser {
    private static let tr = Locale(identifier: "tr_TR")
    private static let units = [
        "tane": "adet", "adet": "adet", "metre": "m", "m": "m", "metrekare": "m²",
        "m²": "m²", "saat": "saat", "gün": "gün", "kilo": "kg", "kilogram": "kg",
        "kg": "kg", "litre": "litre", "takım": "takım", "iş": "iş"
    ]
    private static let unitPrices: Set<String> = [
        "tanesi", "adedi", "adeti", "metresi", "metrekaresi", "saati", "günü",
        "kilosu", "litresi", "birimi", "fiyatı", "birim", "başına", "başına:"
    ]
    private static let small = [
        "bir": 1, "iki": 2, "üç": 3, "dört": 4, "beş": 5, "altı": 6, "yedi": 7, "sekiz": 8, "dokuz": 9,
        "on": 10, "yirmi": 20, "otuz": 30, "kırk": 40, "elli": 50, "altmış": 60, "yetmiş": 70, "seksen": 80, "doksan": 90
    ]

    private static func numbers(in text: String) -> String {
        var output: [String] = []
        var group = 0, total = 0
        func flush() {
            if total + group > 0 { output.append(String(total + group)) }
            total = 0
            group = 0
        }
        for part in text.split(whereSeparator: \.isWhitespace) {
            let word = String(part)
            if let value = small[word] {
                group += value
            } else if word == "yüz", group < 10 {
                group = max(1, group) * 100
            } else if word == "bin", group < 1000, total == 0 {
                total = max(1, group) * 1000
                group = 0
            } else if let value = Int(word), (1...999).contains(value), group == 0 {
                group = value
            } else {
                flush()
                output.append(word)
            }
        }
        flush()
        return output.joined(separator: " ")
    }

    /// Dictation may insert a pause before the price or turn lira into a currency sign.
    /// Keep decimal commas intact and separate prices only at explicit currency boundaries.
    private static func normalizeDictation(_ text: String) -> String {
        text
            .replacingOccurrences(of: #"(?i)\b(?:ka\s+de\s+ve|k\s*[.]?\s*d\s*[.]?\s*v)\b[.]?"#, with: "KDV", options: .regularExpression)
            .replacingOccurrences(of: #"(?i)[,;:]\s*(?=(?:tanesi|adedi|metresi|metrekaresi|saati|günü|birim fiyatı)\b)"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #"(?i)(?<=\p{L})[,:]\s*(?=\d[\d.,]*\s*(?:tl|lira|₺))"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #"(?i)\b(\d+)\s*(?:tl|lira)\s+(\d)\s+kuruş\b"#, with: "$1,0$2 lira", options: .regularExpression)
            .replacingOccurrences(of: #"(?i)\b(\d+)\s*(?:tl|lira)\s+(\d{2})\s+kuruş\b"#, with: "$1,$2 lira", options: .regularExpression)
            .replacingOccurrences(of: #"(?<=\d)\s*₺(?!\d)"#, with: " lira ", options: .regularExpression)
            .replacingOccurrences(of: #"₺\s*(\d+(?:[.,]\d+)*)"#, with: " $1 lira ", options: .regularExpression)
    }

    static func parse(_ text: String, trade: Trade) -> ParsedQuote {
        var result = ParsedQuote(quote: Quote(trade: trade))
        var source = normalizeDictation(String(text.prefix(3000)))
            .replacingOccurrences(of: "’", with: "'")
            .replacingOccurrences(of: #"(?<!\d)[.,]|[.,](?!\d)|[;\n]"#, with: " | ", options: .regularExpression)
            .replacingOccurrences(of: "%", with: " yüzde ")
            .replacingOccurrences(of: "₺", with: " ")
        if let range = source.range(of: #"^\s*[\p{L} ]{1,50}'[aeAE]\b"#, options: .regularExpression) {
            result.quote.customer = String(source[range].dropLast(2)).trimmingCharacters(in: .whitespaces)
            source.removeSubrange(range)
        }
        source = source.lowercased(with: tr)
            .replacingOccurrences(of: #"(?<=\d)(?=tl\b|lira\b|adet\b|tane\b|metre\b|m²|m2\b|kg\b|m\b)"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #"\b(m2|metre kare)\b"#, with: "metrekare", options: .regularExpression)
            .replacingOccurrences(of: #"\b(tl|lira|türk lirası)\b"#, with: " | ", options: .regularExpression)
        source = numbers(in: source)

        func extract(_ pattern: String) -> String? {
            guard let range = source.range(of: pattern, options: .regularExpression) else { return nil }
            let match = String(source[range])
            source.replaceSubrange(range, with: " | ")
            return match
        }

        if let vat = extract(#"\b(?:yüzde\s+\d+\s+kdv|kdv\s+(?:yüzde\s+)?\d+)(?:\s+(?:dahil|dâhil|hariç|ekle))?\b"#) {
            if let rate = Int(vat.filter(\.isNumber)), [1, 10, 20].contains(rate) {
                result.quote.rate = rate
                result.quote.vat = vat.contains("dahil") || vat.contains("dâhil") ? .included : .extra
            } else {
                result.unparsed.append(vat)
            }
        }
        if let validity = extract(#"\b\d+\s+gün\s+geçerli\b"#) {
            if let days = Int(validity.filter(\.isNumber)), (1...365).contains(days) {
                result.quote.validDays = days
            } else {
                result.unparsed.append(validity)
            }
        }
        for fragment in source.split(separator: "|") {
            var words = fragment.split(whereSeparator: \.isWhitespace).map(String.init)
            if words.first == "ve" { words.removeFirst() }
            if words.isEmpty || words == ["teklif"] { continue }
            guard let item = line(words) else {
                result.unparsed.append(words.joined(separator: " "))
                continue
            }
            result.quote.items.append(item)
        }
        return result
    }

    private static func line(_ words: [String]) -> LineItem? {
        let unsupported: Set<String> = ["kdv", "toplam", "indirim", "yüzde", "iskonto", "eksi", "kuruş", "dahil", "hariç"]
        guard unsupported.isDisjoint(with: words) else { return nil }
        let values = words.indices.filter { TL.read(words[$0]) != nil }
        guard (1...2).contains(values.count),
              !words.contains(where: { $0.contains(where: \.isNumber) && TL.read($0) == nil && $0 != "m²" }) else { return nil }

        let first = values[0]
        let unitIndex = first + 1
        let unit = words.indices.contains(unitIndex) ? units[words[unitIndex]] : nil
        let hasQuantity = values.count == 2 || unit != nil || first == 0
        let hasPrice = values.last == words.count - 1 && (!hasQuantity || values.count == 2)
        guard hasPrice || (hasQuantity && values.count == 1) else { return nil }

        let parts = words.indices.compactMap { index -> String? in
            if values.contains(index) || (unit != nil && index == unitIndex) || unitPrices.contains(words[index]) { return nil }
            return words[index]
        }
        let name = parts.joined(separator: " ")
        guard !name.isEmpty, name.count <= 60 else { return nil }
        return LineItem(
            name: String(name.prefix(1)).uppercased(with: tr) + String(name.dropFirst()),
            quantity: hasQuantity ? words[first] : "1",
            unit: unit ?? (name == "işçilik" ? "iş" : "adet"),
            price: hasPrice ? words[words.count - 1] : ""
        )
    }
}
