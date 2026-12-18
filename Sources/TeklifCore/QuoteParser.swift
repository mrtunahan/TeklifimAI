import Foundation

struct ParsedQuote {
    var quote: Quote
    var unparsed: [String] = []
}

/// Parses short dictation into quantities, specifications and price types. The source stays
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
            .replacingOccurrences(of: #"(?i)[,;:]\s*(?=(?:toplam|toplamı|tanesi|adedi|metresi|metrekaresi|saati|günü|birim fiyatı)\b)"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #"(?i)(?<=\p{L})[,:]\s*(?=\d[\d.,]*\s*(?:tl|lira|₺))"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #"(?<=\d)\s*₺(?!\d)"#, with: " lira ", options: .regularExpression)
            .replacingOccurrences(of: #"₺\s*(\d+(?:[.,]\d+)*)"#, with: " $1 lira ", options: .regularExpression)
    }

    static func parse(_ text: String, trade: Trade, prices: PriceBook = PriceBook()) -> ParsedQuote {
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
            .replacingOccurrences(of: #"\bb\s+t\s+u\b"#, with: "btu", options: .regularExpression)
            .replacingOccurrences(of: #"(?<=\d)(?=btu\b|amper\b|volt\b|kw\b|watt\b|a\b|v\b|ma\b|mm|cm\b)"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #"\bmm2\b"#, with: "mm²", options: .regularExpression)
            .replacingOccurrences(of: #"(\d)'(?:dan|den|tan|ten)\b"#, with: "$1 birimden", options: .regularExpression)
            .replacingOccurrences(of: #"\b(?:milimetre ?kare|mm kare)\b"#, with: "mm²", options: .regularExpression)
            .replacingOccurrences(of: #"\bmilimetre\b"#, with: "mm", options: .regularExpression)
            .replacingOccurrences(of: #"\bbtu'?l[ıiuü]k\b"#, with: "btu", options: .regularExpression)
            .replacingOccurrences(of: #"\bamperlik\b"#, with: "amper", options: .regularExpression)
            .replacingOccurrences(of: #"\b(?:liradan|tl'?den)\b"#, with: " birimden | ", options: .regularExpression)
            .replacingOccurrences(of: #"\btoplam fiyat[ıi]?\b"#, with: "toplam", options: .regularExpression)
        // Convert number words before recognizing money and technical dimensions.
        source = numbers(in: source)
            .replacingOccurrences(of: #"(\d) buçuk\b"#, with: "$1,5", options: .regularExpression)
            .replacingOccurrences(of: #"(\d) virgül (\d{1,2})\b"#, with: "$1,$2", options: .regularExpression)
            .replacingOccurrences(of: #"(\d)\s*(?:[x×*]|çarpı)\s*(?=\d)"#, with: "$1x", options: .regularExpression)
            .replacingOccurrences(of: #"\b(\d+) (?:tl|lira) (\d) kuruş\b"#, with: "$1,0$2 lira", options: .regularExpression)
            .replacingOccurrences(of: #"\b(\d+) (?:tl|lira) (\d{2}) kuruş\b"#, with: "$1,$2 lira", options: .regularExpression)
            .replacingOccurrences(of: #"\b(tl|lira|türk lirası)\b"#, with: " | ", options: .regularExpression)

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
            let tokens = fragment.split(whereSeparator: \.isWhitespace).map(String.init)
            for words in splitItems(tokens) where words != ["teklif"] {
                if let item = line(words) {
                    result.quote.items.append(prices.priced(item, trade: trade))
                } else {
                    result.unparsed.append(words.joined(separator: " "))
                }
            }
        }
        return result
    }

    private static let cableSize = #"^\d+x\d+([,.]\d{1,2})?$"#
    private static let specs = [
        "binlik": "binlik", "btu": "BTU", "amper": "amper", "a": "A", "ma": "mA", "volt": "volt", "v": "V",
        "watt": "watt", "w": "W", "kw": "kW", "mm": "mm", "mm²": "mm²", "cm": "cm",
        "inç": "inç", "bar": "bar", "kva": "kVA", "hz": "Hz"
    ]
    private static let totals: Set<String> = ["toplam", "toplamı", "toplamda", "hepsi"]
    private static let unsupported: Set<String> = [
        "kdv", "indirim", "yüzde", "iskonto", "eksi", "kuruş", "dahil", "hariç", "değil", "yanlış", "çarpı", "virgül", "buçuk"
    ]

    // Group technical specifications into single name tokens before identifying
    // quantities. A capacity or a cable cross-section must never multiply a price.
    private static func splitItems(_ input: [String]) -> [[String]] {
        var words: [String] = []
        for word in input {
            if let suffix = specs[word], let last = words.last, let value = TL.read(last) {
                let digits = String(describing: value).replacingOccurrences(of: ".", with: ",")
                words[words.count - 1] = "\(digits) \(suffix)"
            } else if let last = words.last, ["mm", "mm²"].contains(word),
                      last.range(of: cableSize, options: .regularExpression) != nil {
                words[words.count - 1] = last + " " + word
            } else {
                words.append(word)
            }
        }
        var lines: [[String]] = []
        var current: [String] = []
        for (index, word) in words.enumerated() {
            if word == "ve" && current.isEmpty { continue }
            // Unpunctuated lists such as "4 priz 2 sigorta 30 metre kablo".
            if TL.read(word) != nil, index + 1 < words.count,
               let last = current.last, !unitPrices.contains(last), !totals.contains(last),
               !unitPrices.contains(words[index + 1]), !totals.contains(words[index + 1]),
               words[index + 1] != "birimden", TL.read(words[index + 1]) == nil,
               current.first.flatMap(TL.read) != nil {
                if last == "ve" { current.removeLast() }
                if !current.isEmpty { lines.append(current) }
                current = []
            }
            current.append(word)
        }
        if !current.isEmpty { lines.append(current) }
        return lines
    }

    private static func line(_ tokens: [String]) -> LineItem? {
        var words = tokens
        let suffix = words.last == "birimden"
        if suffix { words.removeLast() }
        let isTotal = !totals.isDisjoint(with: words)
        let isUnit = suffix || words.contains { $0 != "fiyatı" && unitPrices.contains($0) }
        guard unsupported.isDisjoint(with: words), !(isTotal && isUnit) else { return nil }
        let values = words.indices.filter { TL.read(words[$0]) != nil }
        guard values.count <= 2 else { return nil }
        for word in words where word.contains(where: \.isNumber) && TL.read(word) == nil {
            guard word == "m²" || word.contains(" ") ||
                word.range(of: cableSize, options: .regularExpression) != nil else { return nil }
        }

        let first = values.first ?? -1
        let unitIndex = first + 1
        let unit = first >= 0 && words.indices.contains(unitIndex) ? units[words[unitIndex]] : nil
        let hasQuantity = values.count == 2 || unit != nil || first == 0
        let hasPrice = values.last == words.count - 1 && (!hasQuantity || values.count == 2)
        guard (hasPrice || (!isUnit && !isTotal && (values.isEmpty || (hasQuantity && values.count == 1)))),
              !(isTotal && words.first.map(totals.contains) == true) else { return nil }
        let parts = words.indices.compactMap { index -> String? in
            let word = words[index]
            if values.contains(index) || (unit != nil && index == unitIndex) ||
                unitPrices.contains(word) || totals.contains(word) { return nil }
            return word
        }
        let name = parts.joined(separator: " ")
        guard !name.isEmpty, name.count <= 60 else { return nil }
        let quantity = hasQuantity ? words[first] : "1"
        var item = LineItem(
            name: String(name.prefix(1)).uppercased(with: tr) + String(name.dropFirst()),
            quantity: quantity,
            unit: unit ?? (name == "işçilik" ? "iş" : "adet"),
            price: hasPrice ? words[words.count - 1] : ""
        )
        if isTotal { item.pricing = .total }
        else if hasPrice && !isUnit && TL.read(quantity) != 1 { item.pricing = .undecided }
        return item
    }
}
