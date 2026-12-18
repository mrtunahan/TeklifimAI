import SwiftUI

struct QuoteEditor: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var archive: Archive
    @EnvironmentObject private var prices: PriceStore
    private let source: Draft
    @State private var quote: Quote
    @State private var preview = false
    @State private var designOpen = false
    @State private var paymentsOpen = false
    @State private var reviewed = false
    @State private var discard = false
    @State private var saved: Quote?

    init(draft: Draft) {
        source = draft
        _quote = State(initialValue: draft.quote)
    }

    private var ready: Bool {
        quote.paymentConflict == nil && quote.totals != nil && (source.warnings.isEmpty || reviewed) &&
        quote.business.count <= 60 && quote.customer.count <= 60 &&
        quote.contact.count <= 60 && quote.note.count <= 240 &&
        quote.items.allSatisfy { $0.name.count <= 60 }
    }

    var body: some View {
        NavigationStack {
            Form {
                if !source.transcript.isEmpty { interpretation }
                Section("Teklif bilgileri") {
                    HStack {
                        TextField("Müşteri adı", text: $quote.customer)
                        if archive.quotes.contains(where: { !$0.customer.isEmpty }) {
                            Menu {
                                ForEach(CustomerHistory.groups(archive.quotes).filter { !$0.id.isEmpty }) { group in
                                    Button(group.name) { quote.customer = group.name }
                                }
                            } label: {
                                Image(systemName: "person.crop.circle.badge.checkmark").frame(width: 44, height: 44)
                            }.accessibilityLabel("Kayıtlı müşteriler")
                        }
                    }
                    Picker("Teklif durumu", selection: $quote.status) {
                        ForEach(QuoteStatus.allCases) { status in
                            Label(status.title, systemImage: status.symbol).tag(status)
                        }
                    }
                    .disabled(!quote.payments.isEmpty)
                    if !quote.payments.isEmpty {
                        Text("Ödeme kaydı olan teklif onaylı kalır.").font(.caption).foregroundStyle(.secondary)
                    }
                    Picker("İş alanı", selection: $quote.trade) {
                        ForEach(Trade.allCases) { Text($0.title).tag($0) }
                    }
                    DisclosureGroup("İşletme bilgileri") {
                        TextField("Ad veya işletme adı", text: $quote.business)
                        TextField("İletişim", text: $quote.contact)
                    }
                    if [quote.customer, quote.business, quote.contact].contains(where: { $0.count > 60 }) {
                        Text("Her alan en fazla 60 karakter olabilir.").foregroundStyle(.red)
                    }
                }

                if quote.status == .approved { paymentSection }
                Section {
                    ForEach($quote.items) { $item in
                        ItemFields(item: $item, trade: quote.trade) {
                            let removedID = item.id
                            quote.items.removeAll { $0.id == removedID }
                        }
                    }
                    .onDelete { quote.items.remove(atOffsets: $0) }
                    HStack {
                        Menu {
                            let savedPrices = prices.book.prices(for: quote.trade)
                            if !savedPrices.isEmpty {
                                Menu("Fiyatlarım") {
                                    ForEach(savedPrices) { price in
                                        Button(price.name + " · " + price.price + " TL / " + price.unit) {
                                            appendService(price.line)
                                        }
                                    }
                                }
                            }
                            ForEach(quote.trade.services) { service in
                                Button(service.name + " · " + service.unit) {
                                    appendService(LineItem(name: service.name, unit: service.unit))
                                }
                            }
                            Button("İşçilik") { appendService(LineItem(name: "İşçilik", unit: "iş")) }
                        } label: {
                            Label("Hazır hizmet", systemImage: "square.grid.2x2")
                        }
                        Spacer()
                        Button { quote.items.append(LineItem()) } label: {
                            Label("Yeni kalem", systemImage: "plus")
                        }
                    }
                    .buttonStyle(.borderless).font(.subheadline.weight(.semibold))
                } header: {
                    Text("Kalemler · \(quote.items.count)")
                } footer: {
                    if quote.items.isEmpty { Text("Bir hizmet seç veya yeni bir kalem ekle.") }
                }

                Section {
                    Button { designOpen = true } label: {
                        LabeledContent("Şablon, logo ve imza", value: quote.appearance.template.title)
                    }
                    if quote.appearance.signature != nil {
                        Label("Bu teklifte imza var", systemImage: "signature").font(.caption)
                    }
                }
                DiscountFields(quote: $quote)
                Section("Vergi ve süre") {
                    Picker("KDV", selection: $quote.vat) {
                        ForEach(VAT.allCases) { Text($0.title).tag($0) }
                    }.pickerStyle(.segmented)
                    .onChange(of: quote.vat) { _, value in
                        if value == .unspecified && quote.rate == 0 { quote.rate = 20 }
                    }
                    if quote.vat != .unspecified {
                        Picker("KDV oranı", selection: $quote.rate) {
                            if quote.rate == 0 { Text("Oran seç").tag(0) }
                            ForEach([1, 10, 20], id: \.self) { Text("%\($0)").tag($0) }
                        }
                    }
                    if quote.rate == 0 {
                        Text("Konuşmada KDV oranı belirtilmedi. Hesaplamak için oran seç.").foregroundStyle(.orange)
                    }
                    Stepper("Geçerlilik · \(quote.validDays) gün", value: $quote.validDays, in: 1...365)
                    DatePicker("Teklif tarihi", selection: $quote.date, displayedComponents: .date)
                }
                Section("Müşteri notu") {
                    TextField("Ödeme ve iş koşulları", text: $quote.note, axis: .vertical).lineLimit(2...6)
                    if quote.note.count > 240 { Text("En fazla 240 karakter yazabilirsin.").foregroundStyle(.red) }
                }
                if let totals = quote.totals {
                    Section("Özet") {
                        if let discount = quote.discount, let deduction = discount.amount(on: quote.subtotal) {
                            LabeledContent("Kalemler toplamı", value: TL.money(quote.subtotal))
                            LabeledContent(discount.label, value: "−" + TL.money(deduction))
                        }
                        LabeledContent("Ara toplam", value: TL.money(totals.net))
                        if quote.vat != .unspecified {
                            LabeledContent("KDV %\(quote.rate)", value: TL.money(totals.tax))
                        }
                        LabeledContent("Toplam", value: TL.money(totals.total)).bold()
                    }.monospacedDigit()
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Teklifi düzenle")
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom) { footer }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Kapat") {
                        if quote == (saved ?? source.quote) { dismiss() } else { discard = true }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kaydet") { if archive.save(quote) { dismiss() } }.disabled(!ready)
                }
            }
            .confirmationDialog("Kaydedilmemiş değişiklikler silinsin mi?", isPresented: $discard, titleVisibility: .visible) {
                Button("Kaydetmeden kapat", role: .destructive) { dismiss() }
                Button("Düzenlemeye dön", role: .cancel) {}
            }
            .sheet(isPresented: $paymentsOpen, onDismiss: {
                if let current = archive.quotes.first(where: { $0.id == quote.id }) {
                    quote = current
                    saved = current
                }
            }) { PaymentSheet(quoteID: quote.id) }
            .sheet(isPresented: $designOpen) {
                DesignEditor(design: quote.appearance, profile: false) { draft in
                    quote.appearance = draft
                    return true
                }
            }
            .navigationDestination(isPresented: $preview) {
                PDFScreen(quote: quote, apply: { design in
                    var updated = quote
                    updated.appearance = design
                    guard archive.save(updated) else { return false }
                    quote = updated
                    saved = updated
                    return true
                }, close: { dismiss() })
            }
            .alert("Kayıt sorunu", isPresented: Binding(get: { archive.error != nil }, set: {
                if !$0 { archive.error = nil }
            })) {
                Button("Tamam", role: .cancel) {}
            } message: { Text(archive.error ?? "") }
        }
        .interactiveDismissDisabled(quote != (saved ?? source.quote))
    }

    private var paymentSection: some View {
        Section("Tahsilat") {
            LabeledContent("Tahsil edilen", value: TL.money(quote.collected))
            if let issue = quote.paymentConflict {
                Text(issue.message).font(.footnote).foregroundStyle(.red)
            } else if let remaining = quote.remaining {
                LabeledContent("Kalan tutar", value: TL.money(remaining))
            }
            Button("Kaydet ve tahsilatları aç") {
                if archive.save(quote) {
                    saved = quote
                    paymentsOpen = true
                }
            }.disabled(!ready)
        }
    }

    private func appendService(_ line: LineItem) {
        let item = prices.book.priced(line, trade: quote.trade)
        if let blank = quote.items.firstIndex(where: { $0.name.isEmpty && $0.price.isEmpty }) {
            quote.items[blank] = item
        } else {
            quote.items.append(item)
        }
    }

    @ViewBuilder private var interpretation: some View {
        Section {
            DisclosureGroup("Kaynak metin") { Text(source.transcript).font(.callout) }
            if !source.warnings.isEmpty {
                Label("Kontrol gerektiren ifadeler", systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange).font(.subheadline.bold())
                Text(source.warnings.joined(separator: " • ")).font(.subheadline)
                Toggle("Bu ifadeleri kontrol ettim", isOn: $reviewed).font(.callout)
            }
        } footer: { Text("Kaydetmeden önce miktarları, fiyatları ve KDV’yi kontrol et.") }
    }

    private var footer: some View {
        VStack(spacing: 10) {
            if let totals = quote.totals {
                HStack {
                    Text("Toplam").foregroundStyle(.secondary)
                    Spacer()
                    Text(TL.money(totals.total)).font(.title3.bold()).monospacedDigit()
                }
            }
            Button {
                if archive.save(quote) { saved = quote; preview = true }
            } label: {
                Label("Kaydet ve PDF’i gör", systemImage: "doc.richtext")
                    .font(.headline).frame(maxWidth: .infinity, minHeight: 34)
            }
            .buttonStyle(.borderedProminent).controlSize(.large).disabled(!ready)
        }
        .padding(.horizontal, 20).padding(.vertical, 12)
        .background(.regularMaterial)
    }
}

private struct DiscountFields: View {
    @Binding var quote: Quote

    private var kind: Binding<Discount.Kind?> {
        Binding(get: { quote.discount?.kind }, set: { selected in
            quote.discount = selected.map { Discount(kind: $0, value: "") }
        })
    }

    var body: some View {
        Section {
            Picker("İndirim", selection: kind) {
                Text("Yok").tag(nil as Discount.Kind?)
                Text("Yüzde").tag(Discount.Kind.percent as Discount.Kind?)
                Text("Tutar").tag(Discount.Kind.fixed as Discount.Kind?)
            }
            if let discount = quote.discount {
                LabeledContent(discount.kind == .percent ? "İndirim (%)" : "İndirim (TL)") {
                    TextField("0", text: Binding(
                        get: { quote.discount?.value ?? "" },
                        set: { quote.discount?.value = $0 }
                    )).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                }
                if quote.items.allSatisfy(\.isValid) && discount.amount(on: quote.subtotal) == nil {
                    Text("İndirim sıfırdan büyük ve kalemler toplamından küçük olmalı.")
                        .font(.caption).foregroundStyle(.red)
                }
            }
        } footer: {
            if quote.discount != nil {
                Text("İndirim tüm kalemlerin toplamına bir kez uygulanır. KDV indirimden sonra hesaplanır.")
            }
        }
    }
}

private struct ItemFields: View {
    @EnvironmentObject private var prices: PriceStore
    @Binding var item: LineItem
    let trade: Trade
    @State private var editing: SavedPrice?
    private var saved: SavedPrice? { prices.book.match(item, trade: trade) }
    let remove: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                TextField("Hizmet veya malzeme", text: $item.name).font(.headline)
                Button(role: .destructive, action: remove) {
                    Image(systemName: "minus.circle").frame(width: 34, height: 34)
                }.accessibilityLabel("Kalemi sil").buttonStyle(.borderless)
            }
            HStack(alignment: .bottom, spacing: 10) {
                VStack(alignment: .leading) {
                    Text("Miktar").font(.caption).foregroundStyle(.secondary)
                    TextField("0", text: $item.quantity).keyboardType(.decimalPad)
                }
                .frame(maxWidth: 84)
                Picker("Birim", selection: $item.unit) {
                    ForEach(LineItem.units, id: \.self) { Text($0).tag($0) }
                }
                .labelsHidden().pickerStyle(.menu).fixedSize()
                VStack(alignment: .leading) {
                    Text(item.pricing == .total ? "Toplam (TL)" : (item.pricing == .undecided ? "Fiyat (TL)" : "Birim fiyat (TL)")).font(.caption).foregroundStyle(.secondary)
                    TextField("0,00", text: $item.price).keyboardType(.decimalPad)
                }
            }
            .textFieldStyle(.roundedBorder)
            if item.pricing == .undecided {
                Label("Söylediğin tutar birim fiyat mı, toplam mı?", systemImage: "exclamationmark.circle")
                    .font(.subheadline.bold()).foregroundStyle(.orange)
            }
            if item.pricing != .unit || (TL.read(item.quantity) ?? 1) != 1 {
                HStack(spacing: 8) {
                    basisChoice(.unit, title: "Birim fiyat")
                    basisChoice(.total, title: "Kalem toplamı")
                }
            }
            if item.name.count > 60 {
                Text("Kalem adı en fazla 60 karakter olabilir.").font(.caption).foregroundStyle(.red)
            } else if item.isValid, let amount = item.amount {
                Text(TL.money(amount)).font(.subheadline.bold()).monospacedDigit()
                    .frame(maxWidth: .infinity, alignment: .trailing)
            } else if item.pricing != .undecided {
                Text("Ad, miktar ve pozitif fiyat gerekli.").font(.caption).foregroundStyle(.secondary)
            }
            if prices.readable && item.pricing == .unit {
                priceActions
            } else if item.pricing == .total && item.isValid {
                Text("Miktarı değiştirsen de kalem toplamı sabit kalır.").font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 5)
        .sheet(item: $editing) { PriceForm(entry: $0) }
    }

    private func basisChoice(_ basis: PriceBasis, title: String) -> some View {
        Button { item.pricing = basis } label: {
            Label(title, systemImage: item.pricing == basis ? "checkmark.circle.fill" : "circle")
                .font(.caption.bold()).padding(.vertical, 9).frame(maxWidth: .infinity)
                .background(Color.accentColor.opacity(item.pricing == basis ? 0.14 : 0.04),
                            in: RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.borderless)
    }

    @ViewBuilder private var priceActions: some View {
        if let saved, TL.read(saved.price) == TL.read(item.price) {
            Label("Fiyatlarımda kayıtlı", systemImage: "checkmark.circle.fill")
                .foregroundStyle(.secondary).font(.caption)
        } else {
            if let saved {
                Button("Kayıtlı fiyatı kullan · " + TL.money(TL.read(saved.price) ?? 0)) {
                    item.price = saved.price
                }.font(.subheadline).buttonStyle(.borderless)
            }
            if item.isValid && item.name.count <= 60 {
                Button {
                    var entry = saved ?? SavedPrice(trade: trade, name: item.name, unit: item.unit)
                    entry.price = item.price
                    editing = entry
                } label: {
                    Label(saved == nil ? "Fiyatlarıma ekle" : "Kayıtlı fiyatı güncelle", systemImage: "tag")
                }.font(.subheadline).buttonStyle(.borderless)
            }
        }
    }
}
