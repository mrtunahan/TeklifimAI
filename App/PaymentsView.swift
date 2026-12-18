import SwiftUI

private struct BalanceCard: View {
    let title: String
    let total: Decimal
    let paid: Decimal

    var body: some View {
        let ratio = total > 0 ? NSDecimalNumber(decimal: paid / total).doubleValue : 0
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(title)
                Spacer()
                Text(TL.money(total)).bold()
            }.font(.subheadline)
            ProgressView(value: min(1, max(0, ratio))).tint(Brand.mint)
                .accessibilityLabel("Tahsil edilen pay")
            ViewThatFits(in: .horizontal) {
                HStack { values }
                VStack(alignment: .leading, spacing: 12) { values }
            }
        }
        .foregroundStyle(.white).monospacedDigit().padding(18)
        .background(Brand.pine, in: RoundedRectangle(cornerRadius: 22))
    }

    @ViewBuilder private var values: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("Tahsil edilen").font(.caption)
            Text(TL.money(paid)).font(.headline).foregroundStyle(Brand.mint)
        }.frame(maxWidth: .infinity, alignment: .leading)
        VStack(alignment: .leading, spacing: 5) {
            Text("Kalan tutar").font(.caption)
            Text(TL.money(total - paid)).font(.headline)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct CollectionsView: View {
    @EnvironmentObject private var archive: Archive
    @EnvironmentObject private var reminders: ReminderCenter
    @State private var dueFilter: DueState?
    @State private var filter = 0
    @State private var search = ""

    var body: some View {
        let summary = CollectionSummary(archive.quotes)
        let results = CustomerHistory.matching(summary.quotes, search: search)
        let matches = results.filter { q in
            if let dueFilter { return q.openDue?.state(at: reminders.now) == dueFilter }
            return filter == 0 || (filter == 1 ? q.remaining != 0 : q.remaining == 0)
        }.sorted { left, right in
            let a = left.openDue?.daysLeft(at: reminders.now) ?? Int.max
            let b = right.openDue?.daysLeft(at: reminders.now) ?? Int.max
            return a < b
        }
        List {
            Section {
                BalanceCard(title: "Onaylanan toplam", total: summary.total, paid: summary.collected)
                    .listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
            } footer: { Text("Tüm dönemlerdeki onaylı teklifler · \(summary.quotes.count) teklif") }
            if summary.quotes.isEmpty {
                ContentUnavailableView("Onaylı teklif yok", systemImage: "banknote",
                   description: Text("Müşteriler ve teklifler bölümünden bir teklifi onaylayarak tahsilat ekleyebilirsin."))
                    .listRowBackground(Color.clear)
            } else {
                DueSummaryView(quotes: results, now: reminders.now, selection: $dueFilter, filter: $filter)
                    .listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
                if let dueFilter {
                    Button(dueFilter.title + " · Filtreyi kaldır") { self.dueFilter = nil }
                } else {
                    Picker("Ödeme durumu", selection: $filter) {
                        Text("Tümü").tag(0)
                        Text("Açık").tag(1)
                        Text("Tamamlanan").tag(2)
                    }.pickerStyle(.segmented).listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
                }
                ForEach(matches) { quote in
                    NavigationLink {
                        PaymentHistoryView(quoteID: quote.id)
                    } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(quote.title).font(.headline)
                            Text(quote.reference + " · " + quote.trade.title).font(.caption).foregroundStyle(.secondary)
                            PaymentLine(quote: quote)
                            if let due = quote.openDue { DueLabel(due: due, now: reminders.now) }
                        }.padding(.vertical, 5)
                    }
                }
                if matches.isEmpty { Text("Bu filtreye uyan teklif yok.").foregroundStyle(.secondary) }
            }
        }
        .searchable(text: $search, prompt: "Müşteri veya teklif ara")
        .navigationTitle("Tahsilatlar").navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
    }
}

private struct PaymentLine: View {
    let quote: Quote
    var body: some View {
        HStack {
            Text("Tahsil edilen\n" + TL.money(quote.collected))
            Spacer()
            Text(quote.remaining == 0 ? "Tamamlandı" : "Kalan\n" + TL.money(quote.remaining ?? 0))
                .multilineTextAlignment(.trailing)
        }.font(.caption.weight(.semibold)).monospacedDigit().foregroundStyle(Color.accentColor)
    }
}

struct PaymentSheet: View {
    let quoteID: UUID
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            PaymentHistoryView(quoteID: quoteID)
                .toolbar { Button("Bitti") { dismiss() } }
        }
    }
}

private struct PaymentHistoryView: View {
    @EnvironmentObject private var archive: Archive
    let quoteID: UUID
    @State private var entry: QuotePayment?

    var body: some View {
        Group {
            if let q = archive.quotes.first(where: { $0.id == quoteID }), q.status == .approved, let total = q.totals?.total {
                List {
                    Section {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(q.title).font(.title3.bold())
                            Text(q.reference + " · " + q.trade.title).font(.caption).foregroundStyle(.secondary)
                        }
                        BalanceCard(title: "Teklif tutarı", total: total, paid: q.collected)
                    }.listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0))
                        .listRowBackground(Color.clear).listRowSeparator(.hidden)
                    if q.remaining == 0 {
                        Label("Tamamı tahsil edildi", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green).listRowBackground(Color.clear)
                    } else {
                        Button {
                            entry = QuotePayment(kind: q.payments.isEmpty ? .deposit : .partial, amount: 0, date: Date())
                        } label: {
                            Label("Ödeme ekle", systemImage: "plus").frame(maxWidth: .infinity)
                        }.buttonStyle(.borderedProminent).controlSize(.large)
                            .listRowBackground(Color.clear).listRowInsets(EdgeInsets())
                    }
                    if (q.remaining ?? 0) > 0 { DueRow(quote: q) }
                    Section {
                        if q.payments.isEmpty { Text("Henüz ödeme eklenmedi.").foregroundStyle(.secondary) }
                        ForEach(q.payments.sorted { $0.date > $1.date }) { payment in
                            Button { entry = payment } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(payment.kind.title).font(.headline)
                                        Text(payment.date, format: .dateTime.day().month(.abbreviated).year())
                                            .font(.caption).foregroundStyle(.secondary)
                                        if !payment.note.isEmpty {
                                            Text(payment.note).font(.footnote).foregroundStyle(.secondary)
                                        }
                                    }
                                    Spacer()
                                    Text(TL.money(payment.amount)).bold().monospacedDigit().layoutPriority(1)
                                    Image(systemName: "pencil").foregroundStyle(Color.accentColor)
                                }.contentShape(Rectangle())
                            }.buttonStyle(.plain)
                        }
                    } header: { Text("Ödeme geçmişi") } footer: {
                        Text("Bu kayıtlar yalnızca takip içindir. Para transferi yapılmaz ve ödeme bilgileri teklif PDF’inde görünmez.")
                    }
                }
                .sheet(item: $entry) { value in
                    PaymentForm(quote: q, initial: value)
                }
            } else {
                ContentUnavailableView("Onaylı teklif bulunamadı", systemImage: "doc.text.magnifyingglass")
            }
        }
        .navigationTitle("Tahsilat takibi").navigationBarTitleDisplayMode(.inline)
    }
}

private struct PaymentForm: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var archive: Archive
    let quote: Quote
    private let editing: Bool
    @State private var entry: QuotePayment
    @State private var value: String
    @State private var confirming = false
    @State private var failure: String?

    init(quote: Quote, initial: QuotePayment) {
        self.quote = quote
        editing = quote.payments.contains { $0.id == initial.id }
        _entry = State(initialValue: initial)
        _value = State(initialValue: initial.amount > 0 ? Self.format(initial.amount) : "")
    }

    private static func format(_ amount: Decimal) -> String {
        NSDecimalNumber(decimal: amount).stringValue.replacingOccurrences(of: ".", with: ",")
    }

    private var available: Decimal { quote.availableForPayment(editing: editing ? entry.id : nil) ?? 0 }
    private var inputIssue: String? {
        guard let amount = TL.readPayment(value), amount > 0 else { return PaymentError.invalidAmount.message }
        return amount > available ? PaymentError.aboveBalance.message : nil
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Ödeme türü", selection: $entry.kind) {
                        ForEach(QuotePayment.Kind.allCases) { kind in Text(kind.title).tag(kind) }
                    }.pickerStyle(.segmented)
                    TextField("Tutar (TL)", text: $value).keyboardType(.decimalPad)
                    Button("Kalanı doldur · " + TL.money(available)) { value = Self.format(available) }
                    if !value.isEmpty, let issue = inputIssue {
                        Text(issue).foregroundStyle(.red).font(.footnote)
                    } else if let amount = TL.readPayment(value) {
                        LabeledContent("Ödeme sonrası kalan", value: TL.money(available - amount))
                    }
                } header: { Text(quote.title + " · " + quote.reference) }
                Section {
                    DatePicker("Ödeme tarihi", selection: $entry.date, in: ...Date(), displayedComponents: .date)
                    TextField("Not (isteğe bağlı)", text: $entry.note, axis: .vertical).lineLimit(1...4)
                }
                if let failure { Text(failure).foregroundStyle(.red) }
                if editing {
                    Button("Ödemeyi sil", role: .destructive) { confirming = true }
                }
            }
            .navigationTitle(editing ? "Ödemeyi düzenle" : "Ödeme ekle").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Vazgeç") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kaydet") {
                        guard let amount = TL.readPayment(value) else { return }
                        entry.amount = amount
                        entry.note = entry.note.trimmingCharacters(in: .whitespacesAndNewlines)
                        commit(removing: false)
                    }.disabled(inputIssue != nil)
                }
            }
            .confirmationDialog("Bu ödeme kaydı silinsin mi?", isPresented: $confirming, titleVisibility: .visible) {
                Button("Ödemeyi sil", role: .destructive) { commit(removing: true) }
                Button("Vazgeç", role: .cancel) {}
            }
        }
    }

    private func commit(removing: Bool) {
        do {
            try archive.changePayment(on: quote.id) { current in
                if removing { try current.removePayment(entry.id) }
                else { try current.recordPayment(entry, editing: editing) }
            }
            dismiss()
        } catch let error as PaymentError {
            failure = error.message
        } catch {
            failure = "Kaydedilemedi. Cihazdaki boş alanı kontrol et."
        }
    }
}
