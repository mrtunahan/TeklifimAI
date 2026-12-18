import SwiftUI

extension QuoteStatus {
    var symbol: String {
        switch self {
        case .pending: "clock"
        case .approved: "checkmark.circle.fill"
        case .rejected: "xmark.circle.fill"
        }
    }

    var color: Color {
        switch self {
        case .pending: .orange
        case .approved: .green
        case .rejected: .red
        }
    }
}

struct QuoteRow: View {
    @EnvironmentObject private var archive: Archive
    let quote: Quote
    var customerContext = false
    let open: () -> Void
    @State private var paymentsOpen = false

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Button(action: open) {
                HStack(spacing: 10) {
                    Image(systemName: quote.trade.icon)
                        .frame(width: 36, height: 36)
                        .foregroundStyle(Color.accentColor)
                        .background(Color.accentColor.opacity(0.10), in: Circle())
                    VStack(alignment: .leading, spacing: 3) {
                        Text(customerContext ? quote.trade.title : quote.title)
                            .font(.headline).lineLimit(2)
                        Text(quote.items.first?.name ?? quote.trade.title)
                            .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    if let total = quote.totals?.total {
                        Text(TL.money(total)).font(.subheadline.bold()).monospacedDigit()
                            .lineLimit(1).minimumScaleFactor(0.75).layoutPriority(1)
                    }
                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                }
                .frame(minHeight: 44).contentShape(Rectangle())
            }.buttonStyle(.plain)
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(quote.reference)
                    Text(quote.date, format: .dateTime.day().month(.abbreviated).year())
                }.font(.caption).foregroundStyle(.secondary)
                Spacer()
                Menu {
                    Picker("Teklif durumu", selection: Binding(
                        get: { quote.status },
                        set: { archive.setStatus($0, for: quote.id) }
                    )) {
                        ForEach(QuoteStatus.allCases) { state in
                            Label(state.title, systemImage: state.symbol).tag(state)
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: quote.status.symbol).foregroundStyle(quote.status.color)
                        Text(quote.status.title).foregroundStyle(.primary)
                        Image(systemName: "chevron.down").font(.caption2)
                    }
                    .font(.caption.bold()).padding(.horizontal, 10).padding(.vertical, 7)
                    .background(quote.status.color.opacity(0.12), in: Capsule())
                    .frame(minHeight: 44)
                }
                .buttonStyle(.borderless)
                .disabled(!quote.payments.isEmpty)
                .accessibilityLabel("Teklif durumu, \(quote.reference)")
                .accessibilityValue(quote.status.title)
            }
            if quote.status == .approved, let remaining = quote.remaining {
                Button { paymentsOpen = true } label: {
                    HStack {
                        Label("Tahsilatlar", systemImage: "banknote")
                        Spacer()
                        Text(remaining == 0 ? "Tamamlandı" : "Kalan " + TL.money(remaining))
                        Image(systemName: "chevron.right").font(.caption)
                    }.font(.caption.bold()).frame(minHeight: 42).contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .sheet(isPresented: $paymentsOpen) { PaymentSheet(quoteID: quote.id) }
            }
        }
    }
}

private struct CustomerSelection: Hashable {
    let key: String
    let title: String
}

struct ArchiveView: View {
    @EnvironmentObject private var archive: Archive
    @EnvironmentObject private var brand: BrandProfile
    @AppStorage("trade") private var trade: Trade = .electrical
    @AppStorage("business") private var business = ""
    @AppStorage("contact") private var contact = ""
    @State private var search = ""
    @State private var filter: QuoteStatus?
    @State private var draft: Draft?
    @State private var pendingDelete: Quote?
    @State private var selected: CustomerSelection?
    @State private var showingCustomers: Bool
    private let customer: CustomerSelection?

    init(showCustomers: Bool = true) {
        _showingCustomers = State(initialValue: showCustomers)
        customer = nil
    }

    private init(customer: CustomerSelection) {
        _showingCustomers = State(initialValue: false)
        self.customer = customer
    }

    private var scoped: [Quote] {
        guard let customer else { return archive.quotes }
        return archive.quotes.filter { CustomerHistory.key($0.customer) == customer.key }
    }

    var body: some View {
        let quotes = scoped
        let matches = CustomerHistory.matching(quotes, search: search, status: showingCustomers ? nil : filter)
        List {
            if customer == nil {
                Picker("Görünüm", selection: $showingCustomers) {
                    Text("Müşteriler").tag(true)
                    Text("Teklifler").tag(false)
                }
                .pickerStyle(.segmented)
                .listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
            }
            if showingCustomers {
                ForEach(CustomerHistory.groups(matches)) { group in
                    customerButton(group)
                }
            } else {
                statusFilter(quotes)
                ForEach(matches) { quote in
                    QuoteRow(quote: quote, customerContext: customer != nil) { draft = Draft(quote: quote) }
                        .swipeActions(allowsFullSwipe: false) {
                            if quote.payments.isEmpty {
                                Button(role: .destructive) { pendingDelete = quote } label: {
                                    Label("Sil", systemImage: "trash")
                                }
                            }
                            Button { draft = Draft(quote: quote.copyForNewCustomer()) } label: {
                                Label("Kopyala", systemImage: "doc.on.doc")
                            }.tint(.accentColor)
                        }
                }
            }
            if matches.isEmpty {
                ContentUnavailableView {
                    Label(quotes.isEmpty ? "Henüz teklif yok" : "Sonuç bulunamadı", systemImage: "doc.text.magnifyingglass")
                } description: {
                    Text(quotes.isEmpty ? "Müşteri adıyla kaydettiğin teklifler burada görünür." : "Aramayı veya durum filtresini değiştir.")
                } actions: {
                    if quotes.isEmpty {
                        Button("Yeni teklif") { startQuote(quotes) }
                    } else {
                        Button("Filtreleri temizle") { search = ""; filter = nil }
                    }
                }.listRowBackground(Color.clear)
            }
        }
        .navigationTitle(customer?.title ?? "Teklif takibi")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar {
            Button { startQuote(quotes) } label: { Label("Yeni teklif", systemImage: "plus") }
        }
        .searchable(text: $search, prompt: "Müşteri, hizmet veya teklif no")
        .navigationDestination(item: $selected) { group in ArchiveView(customer: group) }
        .sheet(item: $draft) { QuoteEditor(draft: $0) }
        .confirmationDialog("Teklifi silmek istiyor musun?", isPresented: Binding(
            get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }
        ), titleVisibility: .visible, presenting: pendingDelete) { quote in
            Button("Teklifi sil", role: .destructive) { archive.delete(quote) }
            Button("Vazgeç", role: .cancel) {}
        }
    }

    private func startQuote(_ quotes: [Quote]) {
        let name = customer.map { $0.key.isEmpty ? "" : $0.title } ?? ""
        let category = customer == nil ? trade : (quotes.first?.trade ?? trade)
        var quote = Quote(trade: category, business: business, contact: contact,
                          customer: name, items: [LineItem()])
        quote.design = brand.design.unsigned
        draft = Draft(quote: quote)
    }

    private func customerButton(_ group: CustomerHistory) -> some View {
        Button { selected = CustomerSelection(key: group.id, title: group.title) } label: {
            HStack(spacing: 12) {
                Image(systemName: group.id.isEmpty ? "person.crop.circle.badge.questionmark" : "person.fill")
                    .foregroundStyle(Color.accentColor).frame(width: 40, height: 40)
                    .background(Color.accentColor.opacity(0.10), in: Circle())
                VStack(alignment: .leading, spacing: 4) {
                    Text(group.title).font(.headline)
                    Text("\(group.quotes.count) teklif · \(group.pendingCount) beklemede")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if let latest = group.quotes.first {
                    Text(latest.date, format: .dateTime.day().month(.abbreviated))
                        .font(.caption).foregroundStyle(.secondary)
                }
                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
            }.frame(minHeight: 48).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }

    private func statusFilter(_ quotes: [Quote]) -> some View {
        Picker("Durum", selection: $filter) {
            Text("Tümü (\(quotes.count))").tag(nil as QuoteStatus?)
            ForEach(QuoteStatus.allCases) { state in
                let count = quotes.filter { $0.status == state }.count
                Text("\(state.title) (\(count))").tag(Optional(state))
            }
        }.pickerStyle(.menu)
    }
}
