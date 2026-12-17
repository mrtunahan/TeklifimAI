import SwiftUI

struct QuoteRow: View {
    let quote: Quote

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: quote.trade.icon)
                .frame(width: 38, height: 38)
                .foregroundStyle(Color.accentColor)
                .background(Color.accentColor.opacity(0.10), in: Circle())
            VStack(alignment: .leading, spacing: 4) {
                Text(quote.title).font(.headline).lineLimit(1)
                Text(quote.date, format: .dateTime.day().month(.wide).year())
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if let total = quote.totals?.total {
                Text(TL.money(total)).font(.subheadline.bold()).monospacedDigit().minimumScaleFactor(0.7)
            }
        }
        .contentShape(Rectangle())
    }
}

struct ArchiveView: View {
    @EnvironmentObject private var archive: Archive
    @State private var search = ""
    @State private var draft: Draft?
    @State private var pendingDelete: Quote?

    private var matches: [Quote] {
        archive.quotes.filter { quote in
            search.isEmpty || [quote.title, quote.trade.title, quote.reference].contains {
                $0.localizedStandardContains(search)
            }
        }
    }

    var body: some View {
        List(matches) { quote in
            Button { draft = Draft(quote: quote) } label: { QuoteRow(quote: quote) }
                .buttonStyle(.plain)
                .swipeActions(allowsFullSwipe: false) {
                    Button(role: .destructive) { pendingDelete = quote } label: {
                        Label("Sil", systemImage: "trash")
                    }
                    Button { draft = Draft(quote: quote.copyForNewCustomer()) } label: {
                        Label("Kopyala", systemImage: "doc.on.doc")
                    }.tint(.accentColor)
                }
        }
        .overlay {
            if matches.isEmpty { ContentUnavailableView.search(text: search) }
        }
        .navigationTitle("Tekliflerim")
        .searchable(text: $search, prompt: "Müşteri, iş alanı veya numara")
        .sheet(item: $draft) { QuoteEditor(draft: $0) }
        .confirmationDialog("Teklifi silmek istiyor musun?", isPresented: Binding(
            get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }
        ), titleVisibility: .visible, presenting: pendingDelete) { quote in
            Button("Teklifi sil", role: .destructive) { archive.delete(quote) }
            Button("Vazgeç", role: .cancel) {}
        }
    }
}
