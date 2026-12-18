import PDFKit
import SwiftUI
import UniformTypeIdentifiers

struct PDFScreen: View {
    @State var quote: Quote
    let apply: (QuoteDesign) -> Bool
    @State private var editing = false
    let close: () -> Void

    var body: some View {
        let file = QuotePDF(quote: quote)
        PDFPreview(data: file.data).id(quote.appearance)
            .navigationTitle("Teklif önizlemesi")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Bitti", action: close) }
            .sheet(isPresented: $editing) {
                DesignEditor(design: quote.appearance, profile: false) { next in
                    guard apply(next) else { return false }
                    quote.appearance = next
                    return true
                }
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 10) {
                    Button { editing = true } label: {
                        Label("Şablon, logo ve imza · " + quote.appearance.template.title, systemImage: "paintpalette")
                            .font(.subheadline.bold()).frame(minHeight: 34)
                    }
                    ShareLink(item: file, preview: SharePreview(file.name, image: Image(systemName: "doc.richtext"))) {
                        Label("PDF’i paylaş", systemImage: "square.and.arrow.up")
                            .font(.headline).frame(maxWidth: .infinity, minHeight: 34)
                    }
                    .buttonStyle(.borderedProminent).controlSize(.large)
                }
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
    private func color(_ hex: String) -> UIColor {
        let n = UInt32(hex, radix: 16) ?? 0
        return UIColor(red: CGFloat(n >> 16) / 255, green: CGFloat((n >> 8) & 255) / 255,
                       blue: CGFloat(n & 255) / 255, alpha: 1)
    }

    private func drawText(_ b: PDFBlock, text: String, rect: CGRect) {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = b.align == "right" ? .right : b.align == "center" ? .center : .left
        paragraph.lineBreakMode = .byCharWrapping
        let string = text.split(whereSeparator: \.isWhitespace).joined(separator: " ") as NSString
        let options: NSStringDrawingOptions = [.usesLineFragmentOrigin, .usesFontLeading]
        var size = CGFloat(b.size)
        while size >= 5 {
            let type = b.font == "serif" ? UIFont(name: "Georgia-Bold", size: size) : nil
            let font = type ?? UIFont.systemFont(ofSize: size, weight: b.font == "bold" ? .bold : .regular)
            let style: [NSAttributedString.Key: Any] = [
                .font: font, .foregroundColor: color(b.color), .paragraphStyle: paragraph
            ]
            let bounds = string.boundingRect(with: CGSize(width: rect.width, height: .greatestFiniteMagnitude),
                                             options: options, attributes: style, context: nil)
            if ceil(bounds.height) <= rect.height || size == 5 {
                let pad = b.font == "note" ? 0 : max(0, (rect.height - ceil(bounds.height)) / 2)
                string.draw(with: rect.offsetBy(dx: 0, dy: pad), options: options, attributes: style, context: nil)
                return
            }
            size = max(5, size - 0.5)
        }
    }

    func render(_ quote: Quote) -> Data {
        guard let totals = quote.totals else { return Data() }
        let design = quote.appearance
        let layout = QuoteLayout(design.template)
        let logo = design.logo.flatMap { UIImage(data: $0) }
        let signature = design.signature.flatMap { UIImage(data: $0) }
        let pages = layout.slices(count: quote.items.count, signed: signature != nil)
        let date = DateFormatter()
        date.locale = Locale(identifier: "tr_TR")
        date.dateFormat = "d MMM yyyy"
        var fields = [
            "$firm": quote.business.isEmpty ? quote.trade.title : quote.business, "$contact": quote.contact,
            "$client": quote.customer.isEmpty ? "Genel teklif" : quote.customer, "$reference": quote.reference,
            "$date": date.string(from: quote.date), "$expires": date.string(from: quote.expiration),
            "$subtotal": TL.money(quote.subtotal), "$net": TL.money(totals.net),
            "$discount": quote.discount?.label ?? "", "$note": quote.note,
            "$vatTitle": quote.vat == .unspecified ? "KDV" : "KDV %\(quote.rate)",
            "$tax": quote.vat == .unspecified ? "Belirtilmedi" : TL.money(totals.tax),
            "$total": TL.money(totals.total)
        ]
        if let value = quote.discount?.amount(on: quote.subtotal) { fields["$reduction"] = "−" + TL.money(value) }

        func paint(_ blocks: [PDFBlock], offset: Int = 0) {
            for block in blocks {
                let rect = CGRect(x: block.x, y: block.y + Double(offset), width: block.width, height: block.height)
                switch block.kind {
                case "text":
                    drawText(block, text: fields[block.value] ?? block.value, rect: rect)
                case "image":
                    guard let artwork = block.value == "logo" ? logo : signature else { continue }
                    let scale = min(rect.width / artwork.size.width, rect.height / artwork.size.height)
                    let size = CGSize(width: scale * artwork.size.width, height: scale * artwork.size.height)
                    artwork.draw(in: CGRect(x: rect.midX - size.width/2, y: rect.midY - size.height/2,
                                            width: size.width, height: size.height))
                case "slant":
                    let path = UIBezierPath()
                    path.move(to: CGPoint(x: rect.minX + 46, y: rect.minY))
                    path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
                    path.addLine(to: CGPoint(x: rect.maxX - 46, y: rect.maxY))
                    path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
                    path.close()
                    color(block.color).setFill()
                    path.fill()
                default:
                    color(block.color).setFill()
                    UIRectFill(rect)
                }
            }
        }

        let a4 = CGRect(x: 0, y: 0, width: 595, height: 842)
        return UIGraphicsPDFRenderer(bounds: a4).pdfData { renderer in
            for (index, range) in pages.enumerated() {
                renderer.beginPage()
                fields["$page"] = "Sayfa \(index + 1) / \(pages.count)"
                paint(logo == nil ? layout.header : layout.logoHeader)
                paint(layout.table, offset: layout.tableY)
                var y = layout.rowY
                for (i, n) in range.enumerated() {
                    let line = quote.items[n]
                    fields["$name"] = line.name
                    fields["$qty"] = "\(line.quantity) \(line.unit)"
                    fields["$rate"] = line.unitPrice.map(TL.money) ?? "Toplu fiyat"
                    fields["$amount"] = TL.money(line.amount ?? 0)
                    paint(i.isMultiple(of: 2) ? layout.row : layout.alternate, offset: y)
                    y += layout.rowHeight
                }
                if index == pages.count - 1 {
                    y += layout.gap
                    paint(quote.discount == nil ? layout.summary : layout.discounted, offset: y)
                    if !quote.note.isEmpty { paint(layout.notes, offset: y) }
                    if signature != nil { paint(layout.signature, offset: layout.signatureY) }
                }
                paint(layout.footer)
            }
        }
    }
}
