import SwiftUI

struct QuoteEditor: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var archive: Archive
    private let source: Draft
    @State private var quote: Quote
    @State private var preview = false
    @State private var reviewed = false
    @State private var discard = false
    @State private var saved: Quote?

    init(draft: Draft) {
        source = draft
        _quote = State(initialValue: draft.quote)
    }

    private var ready: Bool {
        quote.totals != nil && (source.warnings.isEmpty || reviewed) &&
        quote.business.count <= 60 && quote.customer.count <= 60 &&
        quote.contact.count <= 60 && quote.note.count <= 240 &&
        quote.items.allSatisfy { $0.name.count <= 60 }
    }

    var body: some View {
        NavigationStack {
            Form {
                if !source.transcript.isEmpty { interpretation }
                Section("Teklif bilgileri") {
                    TextField("Müşteri adı", text: $quote.customer)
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

                Section {
                    ForEach($quote.items) { $item in
                        ItemFields(item: $item) {
                            let removedID = item.id
                            quote.items.removeAll { $0.id == removedID }
                        }
                    }
                    .onDelete { quote.items.remove(atOffsets: $0) }
                    HStack {
                        Menu {
                            ForEach(quote.trade.services) { service in
                                Button(service.name + " · " + service.unit) {
                                    quote.items.append(LineItem(name: service.name, unit: service.unit))
                                }
                            }
                            Button("İşçilik") { quote.items.append(LineItem(name: "İşçilik", unit: "iş")) }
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

                Section("Vergi ve süre") {
                    Picker("KDV", selection: $quote.vat) {
                        ForEach(VAT.allCases) { Text($0.title).tag($0) }
                    }.pickerStyle(.segmented)
                    if quote.vat != .unspecified {
                        Picker("KDV oranı", selection: $quote.rate) {
                            ForEach([1, 10, 20], id: \.self) { Text("%\($0)").tag($0) }
                        }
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
            .navigationDestination(isPresented: $preview) {
                PDFScreen(quote: quote) { dismiss() }
            }
            .alert("Kayıt sorunu", isPresented: Binding(get: { archive.error != nil }, set: {
                if !$0 { archive.error = nil }
            })) {
                Button("Tamam", role: .cancel) {}
            } message: { Text(archive.error ?? "") }
        }
        .interactiveDismissDisabled(quote != (saved ?? source.quote))
    }

    @ViewBuilder private var interpretation: some View {
        Section {
            DisclosureGroup("Kaynak metin") { Text(source.transcript).font(.callout) }
            if !source.warnings.isEmpty {
                Label("Teklife eklenemeyen ifadeler", systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange).font(.subheadline.bold())
                Text(source.warnings.joined(separator: " • ")).font(.subheadline)
                Toggle("Eksik kalemleri kontrol ettim", isOn: $reviewed).font(.callout)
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

private struct ItemFields: View {
    @Binding var item: LineItem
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
                    Text("Birim fiyat (TL)").font(.caption).foregroundStyle(.secondary)
                    TextField("0,00", text: $item.price).keyboardType(.decimalPad)
                }
            }
            .textFieldStyle(.roundedBorder)
            if item.name.count > 60 {
                Text("Kalem adı en fazla 60 karakter olabilir.").font(.caption).foregroundStyle(.red)
            } else if item.isValid, let amount = item.amount {
                Text(TL.money(amount)).font(.subheadline.bold()).monospacedDigit()
                    .frame(maxWidth: .infinity, alignment: .trailing)
            } else {
                Text("Ad, miktar ve pozitif birim fiyat gerekli.").font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 5)
    }
}
