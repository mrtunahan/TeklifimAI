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
            .replacingOccurrences(of: #"(?i)[.,;:]\s*(?=(?:her biri|tanesini|adet başına|metrekare başına|saat başına|toplam|toplamı|tanesi|adedi|metresi|metrekaresi|saati|günü|birim fiyatı)\b)"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #"(?i)(?<=\p{L})[,:]\s*(?=\d[\d.,]*\s*(?:tl|lira|₺))"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #"(?<=\d)\s*₺(?!\d)"#, with: " lira ", options: .regularExpression)
            .replacingOccurrences(of: #"₺\s*(\d+(?:[.,]\d+)*)"#, with: " $1 lira ", options: .regularExpression)
    }

    /// Normalize everyday speech before splitting on lira, so "500 lira düş"
    /// remains part of a discount command rather than a new line price.
    private static func spokenPhrases(_ text: String, trade: Trade) -> String {
        var value = text
        func replace(_ pattern: String, _ template: String) {
            value = value.replacingOccurrences(of: pattern, with: template, options: .regularExpression)
        }
        replace(#"\b(?:bir de ayrıca|bir de|ayrıca|buna ek olarak|üstüne bir de|üstüne)\b"#, " | ")
        replace(#"\b(?:teklif hazırla|teklif hazırlayalım|teklif oluştur|teklif yapalım)\b"#, " ")
        replace(#"\bmalzemeler\b"#, "malzeme")
        replace(#"\bişçilik (?:de|da|için)\b"#, "işçilik")
        replace(#"\b(?:yanlış söyledim|pardon)\s*(?:\|\s*)?(?=\S+ değil\b)"#, " | ")
        replace(#"\b(?:metre tül|metretül)\b"#, "metre")
        replace(#"\bsaatlik\b"#, "saat")
        replace(#"\bgünlük\b"#, "gün")
        replace(#"\b(?:metrekare|m²) başına\b"#, "metrekaresi")
        replace(#"\bmetre başına\b"#, "metresi")
        replace(#"\bsaat başına\b"#, "saati")
        replace(#"\b(?:adet başına|her biri|tane başı)\b"#, "tanesi")
        replace(#"\bbirim fiyat\b"#, "birim fiyatı")
        replace(#"\b(?:tanesini|tanesine)\b"#, "tanesi")
        replace(#"\bmetresini\b"#, "metresi")
        replace(#"\bmetrekaresini\b"#, "metrekaresi")
        replace(#"\b(?:klima takacağız|klima takalım)\b"#, "klima montajı")
        replace(#"\b(?:takacağız|takalım|takılacak|döşeyeceğiz|döşeyelim|döşenecek|yapacağız|yapalım|yapılacak|uygulayacağız|sürelim|süreceğiz|temizleyeceğiz|çekeceğiz)\b"#, " ")
        replace(#"\bbine (?=yaparız|anlaştık|olur)"#, "bin ")
        if trade == .plumbing {
            replace(#"\b(\d+)'?l[ıiüu]k\b"#, "$1’lik")
            replace(#"\byirmilik\b"#, "20’lik")
            replace(#"\byirmi beşlik\b"#, "25’lik")
        }
        if trade == .tiling {
            replace(#"\baltmışa altmış\b"#, "60x60")
            replace(#"\botuza altmış\b"#, "30x60")
            replace(#"\baltmışa yüz yirmi\b"#, "60x120")
            replace(#"\b(\d{1,3})'?[ae]\s+(\d{1,3})\b"#, "$1x$2")
        }
        return value
    }

    private static func terms(in source: inout String, result: inout ParsedQuote) {
        func extract(_ pattern: String) -> String? {
            guard let range = source.range(of: pattern, options: .regularExpression) else { return nil }
            let match = String(source[range])
            source.replaceSubrange(range, with: " | ")
            return match
        }

        if let percent = extract(#"\b(?:toplamdan )?yüzde \d+(?:[.,]\d{1,2})? (?:indirim|iskonto) (?:yap|uygula|düş)\b"#) {
            if let value = percent.split(separator: " ").first(where: { TL.read(String($0)) != nil }) {
                result.quote.discount = Discount(kind: .percent, value: String(value))
            }
        }
        if let fixed = extract(#"\btoplamdan [\d.,]+ (?:lira|tl) (?:düş|indir|çıkar|indirim yap)\b"#) {
            if result.quote.discount == nil {
                result.quote.discount = Discount(kind: .fixed, value: String(fixed.split(separator: " ")[1]))
            } else {
                result.quote.discount = nil
                result.unparsed.append("Birden fazla indirim var. Tek bir indirim seç.")
            }
        }

        if let vat = extract(#"\b(?:yüzde \d+ kdv|kdv (?:yüzde )?\d+)(?: (?:dahil|dâhil|hariç|ekle))?(?: olsun)?\b"#) {
            if let rate = Int(vat.filter(\.isNumber)), [1, 10, 20].contains(rate) {
                result.quote.rate = rate
                result.quote.vat = vat.contains("dahil") || vat.contains("dâhil") ? .included : .extra
            } else {
                result.unparsed.append(vat)
            }
        } else if let vat = extract(#"\bkdv (?:dahil|dâhil|hariç|ekle)(?: olsun)?\b"#) {
            // No assumed tax rate. Until the user picks one, totals and PDF are disabled.
            result.quote.vat = vat.contains("hil") ? .included : .extra
            result.quote.rate = 0
        }
        if let validity = extract(#"\b(?:teklif(?:imiz)? )?\d+ (?:gün|hafta) geçerli(?: olsun)?\b"#) {
            let factor = validity.contains("hafta") ? 7 : 1
            if let count = Int(validity.filter(\.isNumber)), (1...(365 / factor)).contains(count) {
                result.quote.validDays = count * factor
            } else {
                result.unparsed.append(validity)
            }
        }
        var notes: [String] = []
        for subject in ["malzeme", "işçilik"] {
            if let note = extract("\\b" + subject + #" (?:dahil|dâhil|hariç)(?: olsun)?\b"#) {
                let label = subject == "malzeme" ? "Malzeme" : "İşçilik"
                notes.append(label + (note.contains("hariç") ? " hariç." : " dahil."))
            }
        }
        result.quote.note = notes.joined(separator: " ")
        let plain = source.trimmingCharacters(in: CharacterSet(charactersIn: " |"))
        if !notes.isEmpty, plain.range(of: #"^[\d.,]+ (?:lira|tl)(?: olsun)?$"#, options: .regularExpression) != nil {
            source = "iş bedeli toplam " + plain
        }
    }

    private static func cleaned(_ text: String) -> String {
        var value = text.trimmingCharacters(in: .whitespaces)
        value = value.replacingOccurrences(of: #"^(?:ve |sonra |artı )+"#, with: "", options: .regularExpression)
        value = value.replacingOccurrences(of: #"(?:^| )(?:olsun|yaz|yazalım|ekle|ekleyelim|tutsun|hesapla|olarak yaz)$"#, with: "", options: .regularExpression)
        value = value.replacingOccurrences(of: #"^([\d.,]+) (?:yaparız|anlaştık|olur)$"#, with: "iş bedeli toplam $1", options: .regularExpression)
        // Repeated phrase corrections such as "4 priz pardon 5 priz".
        value = value.replacingOccurrences(of: #"^\d+ ([\p{L} ]{1,40}) pardon (\d+) \1(?= |$)"#, with: "$2 $1", options: .regularExpression)
        // Inline corrections require a service after the replacement quantity.
        value = value.replacingOccurrences(of: #"^(\d+) (?:adet |tane )?değil (\d+) (?=(?:(?:adet|tane) )?(?!adet$|tane$)\p{L})"#, with: "$2 ", options: .regularExpression)
        return value
    }

    private static func applyCorrection(_ words: [String], result: inout ParsedQuote) -> Bool {
        guard (3...4).contains(words.count), words[1] == "değil" else { return false }
        guard let index = result.quote.items.indices.last, let old = TL.read(words[0]), let new = TL.read(words[2]),
              new > 0, TL.read(result.quote.items[index].quantity) == old,
              words.count == 3 || units[words[3]] == result.quote.items[index].unit else {
            result.unparsed.append(words.joined(separator: " "))
            return true
        }
        result.quote.items[index].quantity = words[2]
        return true
    }

    static func parse(_ text: String, trade: Trade, prices: PriceBook = PriceBook()) -> ParsedQuote {
        var result = ParsedQuote(quote: Quote(trade: trade))
        var source = normalizeDictation(String(text.prefix(3000)))
            .replacingOccurrences(of: "’", with: "'")
            .replacingOccurrences(of: #"(?<!\d)[.,]|[.,](?!\d)|[;\n]"#, with: " | ", options: .regularExpression)
            .replacingOccurrences(of: "%", with: " yüzde ")
            .replacingOccurrences(of: "₺", with: " ")
        if let range = source.range(of: #"(?i)^\s*[\p{L} ]{1,45} (?:bey|hanım) için\b"#, options: .regularExpression) {
            result.quote.customer = String(source[range].dropLast(5)).trimmingCharacters(in: .whitespaces)
            source.removeSubrange(range)
        } else if let range = source.range(of: #"(?i)^\s*[\p{L} ]{1,45} (?:beye|hanıma)\b"#, options: .regularExpression) {
            result.quote.customer = String(source[range].dropLast()).trimmingCharacters(in: .whitespaces)
            source.removeSubrange(range)
        } else if let range = source.range(of: #"^\s*[\p{L} ]{1,50}'[aeAE]\b"#, options: .regularExpression) {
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
        source = numbers(in: spokenPhrases(source, trade: trade))
            .replacingOccurrences(of: #"(\d) buçuk\b"#, with: "$1,5", options: .regularExpression)
            .replacingOccurrences(of: #"(\d) virgül (\d{1,2})\b"#, with: "$1,$2", options: .regularExpression)
            .replacingOccurrences(of: #"(\d)\s*(?:[x×*]|çarpı)\s*(?=\d)"#, with: "$1x", options: .regularExpression)
            .replacingOccurrences(of: #"\b(\d+) (?:tl|lira) (\d) kuruş\b"#, with: "$1,0$2 lira", options: .regularExpression)
            .replacingOccurrences(of: #"\b(\d+) (?:tl|lira) (\d{2}) kuruş\b"#, with: "$1,$2 lira", options: .regularExpression)
            .replacingOccurrences(of: #"\b(?:re|r)\s*32\b"#, with: "r32", options: .regularExpression)
            .replacingOccurrences(of: #"\b(?:re|r)\s*410\s*a\b"#, with: "r410a", options: .regularExpression)
            .replacingOccurrences(of: #"(?:^|\| )([\d.,]+) (?:tl|lira) (?:da )?işçilik(?= (?:ekle|yaz|olsun|\|)|$)"#, with: "| işçilik $1 lira", options: .regularExpression)
        terms(in: &source, result: &result)
        source = source.replacingOccurrences(of: #"\b(tl|lira|türk lirası)\b"#, with: " | ", options: .regularExpression)
        for fragment in source.split(separator: "|") {
            let tokens = cleaned(String(fragment)).split(whereSeparator: \.isWhitespace).map(String.init)
            if applyCorrection(tokens, result: &result) { continue }
            for words in splitItems(tokens) where words != ["teklif"] {
                if let item = line(words, trade: trade) {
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
        "derece": "derece", "inç": "inç", "bar": "bar", "kva": "kVA", "hz": "Hz"
    ]
    private static let totals: Set<String> = ["toplam", "toplamı", "toplamda", "hepsi"]
    private static let unsupported: Set<String> = [
        "pardon", "kdv", "indirim", "yüzde", "iskonto", "eksi", "kuruş", "dahil", "hariç", "değil", "yanlış", "çarpı", "virgül", "buçuk"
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

    private static func line(_ tokens: [String], trade: Trade) -> LineItem? {
        var words = tokens
        let suffix = words.last == "birimden"
        if suffix { words.removeLast() }
        let isTotal = !totals.isDisjoint(with: words)
        let isUnit = suffix || words.contains { $0 != "fiyatı" && unitPrices.contains($0) }
        guard unsupported.isDisjoint(with: words), !(isTotal && isUnit) else { return nil }
        let values = words.indices.filter { TL.read(words[$0]) != nil }
        guard values.count <= 2 else { return nil }
        for word in words where word.contains(where: \.isNumber) && TL.read(word) == nil {
            guard ["m²", "r32", "r410a"].contains(word) || word.contains(" ") ||
                word.range(of: #"^\d+’lik$"#, options: .regularExpression) != nil ||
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
        let acronyms = ["mdf": "MDF", "pprc": "PPRC", "pvc": "PVC", "led": "LED", "nym": "NYM",
                        "r32": "R32", "r410a": "R410A"]
        let name = parts.map { acronyms[$0] ?? $0 }.joined(separator: " ")
        let service = trade.service(named: name)
        guard !name.isEmpty, name.count <= 60 else { return nil }
        let quantity = hasQuantity ? words[first] : "1"
        var item = LineItem(
            name: service?.name ?? (String(name.prefix(1)).uppercased(with: tr) + String(name.dropFirst())),
            quantity: quantity,
            unit: unit ?? service?.unit ?? (name == "işçilik" ? "iş" : "adet"),
            price: hasPrice ? words[words.count - 1] : ""
        )
        if isTotal { item.pricing = .total }
        else if hasPrice && !isUnit && TL.read(quantity) != 1 { item.pricing = .undecided }
        return item
    }
}
