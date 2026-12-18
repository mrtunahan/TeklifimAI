import PDFKit
import SwiftUI
import UniformTypeIdentifiers

struct PDFScreen: View {
    let quote: Quote
    let close: () -> Void

    var body: some View {
        let file = QuotePDF(quote: quote)
        PDFPreview(data: file.data)
            .navigationTitle("Teklif önizlemesi")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Bitti", action: close) }
            .safeAreaInset(edge: .bottom) {
                ShareLink(item: file, preview: SharePreview(file.name, image: Image(systemName: "doc.richtext"))) {
                    Label("PDF’i paylaş", systemImage: "square.and.arrow.up")
                        .font(.headline).frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.borderedProminent).controlSize(.large)
                .padding().background(.regularMaterial)
            }
    }
}

private struct PDFPreview: UIViewRepresentable {
    let data: Data
    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.displayMode = .singlePageContinuous
        view.document = PDFDocument(data: data)
        view.autoScales = true
        return view
    }

    func updateUIView(_ uiView: PDFView, context: Context) {}
}

private struct QuotePDF: Transferable {
    let name: String
    let data: Data

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .pdf) { (file: QuotePDF) in file.data }
            .suggestedFileName { file in file.name }
    }

    init(quote: Quote) {
        name = "Teklif-\(quote.reference).pdf"
        data = Renderer().render(quote)
    }
}

private struct Renderer {
    let page = CGRect(x: 0, y: 0, width: 595, height: 842)
    let ink = UIColor(red: 0.03, green: 0.17, blue: 0.16, alpha: 1)
    let green = UIColor(red: 0.01, green: 0.35, blue: 0.29, alpha: 1)
    let pale = UIColor(red: 0.91, green: 0.97, blue: 0.94, alpha: 1)

    // Fit long customer names and monetary values without clipping the right edge.
    private func draw(_ value: String, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat,
                      size: CGFloat = 11, bold: Bool = false, right: Bool = false,
                      color: UIColor? = nil, height: CGFloat = 22) {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = right ? .right : .left
        paragraph.lineBreakMode = .byCharWrapping
        let text = value.split(whereSeparator: \.isWhitespace).joined(separator: " ") as NSString
        let rect = CGRect(x: x, y: y, width: width, height: height)
        let options: NSStringDrawingOptions = [.usesLineFragmentOrigin, .usesFontLeading]
        var pointSize = size
        while pointSize >= 5 {
            let attributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: pointSize, weight: bold ? .semibold : .regular),
                .foregroundColor: color ?? ink, .paragraphStyle: paragraph
            ]
            let bounds = text.boundingRect(with: CGSize(width: width, height: .greatestFiniteMagnitude),
                                          options: options, attributes: attributes, context: nil)
            if bounds.height <= height || pointSize == 5 {
                text.draw(with: rect, options: options, attributes: attributes, context: nil)
                return
            }
            pointSize -= 0.5
        }
    }

    func render(_ quote: Quote) -> Data {
        guard let totals = quote.totals else { return Data() }
        let date = DateFormatter()
        date.locale = Locale(identifier: "tr_TR")
        date.dateFormat = "dd MMM yyyy"
        let columns: [(String, CGFloat, CGFloat)] = [
            ("HİZMET / MALZEME", 46, 185), ("MİKTAR", 234, 75),
            ("BİRİM FİYAT", 314, 111), ("TUTAR", 430, 119)
        ]
        return UIGraphicsPDFRenderer(bounds: page).pdfData { context in
            var y: CGFloat = 0
            var number = 0
            func beginPage(showColumns: Bool) {
                number += 1
                context.beginPage()
                green.setFill()
                UIRectFill(CGRect(x: 36, y: 32, width: 40, height: 5))
                draw("Fiyat teklifi", 36, 50, 280, size: 26, bold: true, height: 38)
                draw(quote.reference, 310, 52, 249, size: 14, bold: true, right: true, color: green)
                draw(date.string(from: quote.date), 310, 74, 249, right: true)
                draw(quote.business.isEmpty ? quote.trade.title : quote.business, 36, 99, 315,
                     size: 14, bold: true, height: 36)
                draw(quote.contact, 36, 138, 315, size: 10, height: 28)
                draw("SON GEÇERLİLİK", 357, 103, 202, size: 9, bold: true, right: true, color: green)
                draw(date.string(from: quote.expiration), 357, 120, 202, right: true)
                draw("Müşteri   /   " + (quote.customer.isEmpty ? "Genel teklif" : quote.customer),
                     36, 170, 523, size: 12, bold: true, height: 30)
                draw("Teklifim AI     ·     Fiyat teklifidir. Fatura yerine geçmez.", 36, 796, 442, size: 9, color: green)
                draw("Sayfa \(number)", 480, 796, 79, size: 9, right: true)
                y = 204
                if showColumns {
                    green.setFill()
                    UIRectFill(CGRect(x: 36, y: y, width: 523, height: 28))
                    for (index, column) in columns.enumerated() {
                        draw(column.0, column.1, y + 8, column.2, size: 9, bold: true, right: index > 0, color: .white)
                    }
                    y += 28
                }
            }

            beginPage(showColumns: true)
            for (index, item) in quote.items.enumerated() {
                if y + 48 > 770 { beginPage(showColumns: true) }
                if index.isMultiple(of: 2) {
                    pale.setFill()
                    UIRectFill(CGRect(x: 36, y: y, width: 523, height: 48))
                }
                let values = [item.name, "\(item.quantity) \(item.unit)", item.unitPrice.map(TL.money) ?? "Toplu fiyat",
                              TL.money(item.amount ?? 0)]
                for (n, column) in columns.enumerated() {
                    draw(values[n], column.1, y + 8, column.2, size: 10, bold: n == 3, right: n > 0, height: 33)
                }
                y += 48
            }

            let hasNote = !quote.note.isEmpty
            let summaryHeight: CGFloat = (hasNote ? 197 : 104) + (quote.discount == nil ? 0 : 44)
            if y + summaryHeight > 776 { beginPage(showColumns: false) }
            y += 15
            if let discount = quote.discount, let value = discount.amount(on: quote.subtotal) {
                draw("Kalemler toplamı", 236, y, 138)
                draw(TL.money(quote.subtotal), 380, y, 169, right: true)
                y += 22
                draw(discount.label, 236, y, 138)
                draw("−" + TL.money(value), 380, y, 169, right: true)
                y += 22
            }
            draw("Ara toplam", 246, y, 130)
            draw(TL.money(totals.net), 380, y, 169, right: true)
            y += 22
            let taxLabel = quote.vat == .unspecified ? "KDV" : "KDV %\(quote.rate)"
            draw(taxLabel, 246, y, 130)
            draw(quote.vat == .unspecified ? "Belirtilmedi" : TL.money(totals.tax), 380, y, 169, right: true)
            y += 22
            green.setFill()
            UIRectFill(CGRect(x: 236, y: y, width: 323, height: 36))
            draw("Toplam", 246, y + 9, 90, size: 14, bold: true, color: .white)
            draw(TL.money(totals.total), 337, y + 9, 212, size: 14, bold: true, right: true, color: .white)
            if hasNote {
                draw("NOTLAR", 36, y + 49, 523, size: 9, bold: true, color: green)
                draw(quote.note, 36, y + 67, 523, height: 68)
            }
        }
    }
}
