import Foundation

enum QuoteTemplate: String, CaseIterable, Codable, Identifiable {
    case modern, corporate, classic
    var id: String { rawValue }
    var title: String {
        switch self {
        case .modern: "Modern"
        case .corporate: "Kurumsal"
        case .classic: "Klasik"
        }
    }
}

/// Kept with the quote so a reprint is independent of later profile changes.
struct QuoteDesign: Codable, Hashable {
    var template = QuoteTemplate.modern
    var logo: Data?
    var signature: Data?
    var unsigned: Self { Self(template: template, logo: logo) }
}

/// A4 drawing primitives in points. The iOS renderer and browser preview use
/// the same positions and field names. Bounds include space for wrapped text.
struct PDFBlock: Codable {
    let kind: String
    let x, y, width, height: Double
    let color: String
    var value = ""
    var font = "regular"
    var size: Double = 0
    var align = "left"

    static func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ color: String, slant: Bool = false) -> Self {
        Self(kind: slant ? "slant" : "box", x: x, y: y, width: w, height: h, color: color)
    }

    static func image(_ key: String, _ x: Double, _ y: Double, _ w: Double, _ h: Double) -> Self {
        Self(kind: "image", x: x, y: y, width: w, height: h, color: "", value: key)
    }

    static func text(_ value: String, _ x: Double, _ y: Double, _ w: Double, _ h: Double,
                     _ size: Double, _ color: String, _ font: String = "regular", _ align: String = "left") -> Self {
        Self(kind: "text", x: x, y: y, width: w, height: h, color: color, value: value,
             font: font, size: size, align: align)
    }
}

struct QuoteLayout: Encodable {
    let template: QuoteTemplate
    let title: String
    let accent: String
    let header, logoHeader, table, row, alternate, summary, discounted, notes, signature, footer: [PDFBlock]
    let tableY = 208
    let rowY = 238
    let rowHeight = 44
    let pageLimit = 11
    let lastLimit = 8
    let signedLimit = 6
    let gap = 22
    let signatureY = 658

    init(_ style: QuoteTemplate) {
        template = style
        title = style.title
        let classic = style == .classic
        let corporate = style == .corporate
        let ink = classic ? "352528" : corporate ? "122B4C" : "103B39"
        let color = classic ? "762E3F" : corporate ? "225CCE" : "006F61"
        let tint = classic ? "F8F4EE" : corporate ? "EDF3FC" : "E4F6EF"
        let rule = classic ? "D8C9B2" : "D7E1E5"
        let muted = classic ? "726253" : "526473"
        let display = classic ? "serif" : "bold"
        accent = color

        func top(_ logo: Bool) -> [PDFBlock] {
            var blocks: [PDFBlock] = []
            func company(_ x: Double, _ y: Double, _ w: Double, _ light: Bool = false) {
                let offset: Double = logo ? 76 : 0
                if logo {
                    if light { blocks.append(.box(x, y - 1, 65, 58, "FFFFFF")) }
                    blocks.append(.image("logo", x + 3, y + 2, 59, 52))
                }
                blocks += [
                    .text("$firm", x + offset, y, w - offset, 32, 14, light ? "FFFFFF" : ink, display),
                    .text("$contact", x + offset, y + 33, w - offset, 24, 9.5, light ? "DAE8FF" : muted)
                ]
            }
            switch style {
            case .modern:
                blocks += [
                    .box(40, 35, 39, 5, color), .box(83, 35, 12, 5, "69DBAF"),
                    .text("Fiyat teklifi", 40, 45, 225, 45, 31, ink, "bold"),
                    .text("$reference", 41, 92, 215, 16, 10, color, "bold"),
                    .box(40, 126, 515, 1, rule)
                ]
                company(279, 43, 276)
            case .corporate:
                blocks += [
                    .box(0, 0, 595, 119, ink), .box(0, 119, 595, 4, color),
                    .box(320, 0, 83, 119, "18385F", slant: true),
                    .box(371, 0, 78, 119, "204777", slant: true),
                    .text("FİYAT TEKLİFİ", 340, 32, 215, 36, 23, "FFFFFF", "bold", "right"),
                    .text("$reference", 366, 72, 189, 18, 11, "DAE8FF", "bold", "right")
                ]
                company(40, 30, 290, true)
            case .classic:
                blocks += [
                    .box(40, 25, 515, 1.3, color), .box(40, 29, 515, 0.6, "BEA079"),
                    .text("$reference", 375, 47, 180, 21, 12, color, "serif", "right"),
                    .text("Fiyat Teklifi", 70, 99, 455, 37, 25, color, "serif", "center"),
                    .box(40, 119, 141, 0.7, "BEA079"), .box(414, 119, 141, 0.7, "BEA079")
                ]
                company(40, 37, 319)
            }
            let y: Double = classic ? 149 : 143
            if corporate { blocks.append(.box(40, y + 3, 3, 40, color)) }
            let left: Double = corporate ? 52 : 40
            blocks += [
                .text("MÜŞTERİ", left, y, 239, 13, 8.5, color, "bold"),
                .text("$client", left, y + 14, 241, 34, 13, ink, display),
                .text("DÜZENLEME", 310, y, 112, 13, 8.5, color, "bold"),
                .text("$date", 310, y + 17, 112, 23, 11, ink, "bold"),
                .text("SON GEÇERLİLİK", 427, y, 128, 13, 8.5, color, "bold", "right"),
                .text("$expires", 427, y + 17, 128, 23, 11, ink, "bold", "right")
            ]
            return blocks
        }
        header = top(false)
        logoHeader = top(true)

        let columns: [(Double, Double, String, String)] = [
            (52, 192, "HİZMET / MALZEME", "$name"), (250, 79, "MİKTAR", "$qty"),
            (337, 99, "BİRİM FİYAT", "$rate"), (444, 99, "TUTAR", "$amount")
        ]
        var heading: [PDFBlock] = [.box(40, 0, 515, 30, corporate ? ink : tint)]
        if classic { heading += [.box(40, 0, 515, 1, color), .box(40, 29, 515, 0.6, color)] }
        var line: [PDFBlock] = [.box(40, 43.4, 515, 0.6, rule)]
        for (i, col) in columns.enumerated() {
            let alignment = i == 0 ? "left" : "right"
            heading.append(.text(col.2, col.0, 1, col.1, 28, 8.6, corporate ? "FFFFFF" : color, "bold", alignment))
            line.append(.text(col.3, col.0, 3, col.1, 38, 10.5, ink, i == 3 ? "bold" : "regular", alignment))
        }
        table = heading
        row = line
        alternate = corporate ? [.box(40, 0, 515, 44, "F3F7FC")] + line : line

        func sums(_ discount: Bool) -> [PDFBlock] {
            var cells: [PDFBlock] = []
            let fields = (discount ? [("Kalemler toplamı", "$subtotal"), ("$discount", "$reduction")] : [])
                + [("Ara toplam", "$net"), ("$vatTitle", "$tax")]
            var y = 0.0
            for (label, number) in fields {
                cells.append(.text(label, 301, y, 111, 21, 10, muted))
                cells.append(.text(number, 414, y, 129, 21, 10, ink, "regular", "right"))
                y += 21
            }
            y += 7
            if classic {
                cells += [.box(290, y, 265, 1, color), .box(290, y + 42, 265, 0.8, color)]
            } else {
                cells.append(.box(290, y, 265, 42, corporate ? color : ink))
            }
            let text = classic ? color : "FFFFFF"
            cells += [.text("TOPLAM", 301, y, 72, 42, 10, text, "bold"),
                      .text("$total", 374, y, 169, 42, 16, text, display, "right")]
            return cells
        }
        summary = sums(false)
        discounted = sums(true)
        notes = [.text("NOTLAR VE KOŞULLAR", 40, 1, 226, 18, 8.5, color, "bold"),
                 .text("$note", 40, 21, 226, 110, 10, muted, "note")]
        let sx: Double = corporate ? 377 : 40
        signature = [
            .image("signature", sx + 3, 0, 167, 65), .box(sx, 68, 178, 0.7, rule),
            .text("YETKİLİ İMZASI", sx, 73, 178, 15, 8.5, color, "bold", "center")
        ]
        footer = [.box(40, 780, 515, 0.8, classic ? "BEA079" : rule),
                  .text("Fiyat teklifidir. Fatura yerine geçmez.", 40, 789, 365, 18, 9, muted),
                  .text("$page", 420, 789, 135, 18, 9, color, "bold", "right")]
    }

    func slices(count: Int, signed: Bool) -> [Range<Int>] {
        guard count > 0 else { return [] }
        let last = signed ? signedLimit : lastLimit
        var start = 0
        var pages: [Range<Int>] = []
        while count - start > last {
            let size = min(pageLimit, count - start - 2)
            pages.append(start..<(start + size))
            start += size
        }
        pages.append(start..<count)
        return pages
    }
}
