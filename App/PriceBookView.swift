import SwiftUI

@MainActor
final class PriceStore: ObservableObject {
    @Published private(set) var book = PriceBook()
    private let url = URL.applicationSupportDirectory.appending(path: "Fiyatlar.json")
    private(set) var readable = true

    init() {
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        do {
            book = try JSONDecoder().decode(PriceBook.self, from: Data(contentsOf: url))
        } catch {
            readable = false
        }
    }

    func write(_ next: PriceBook) -> Bool {
        guard readable else { return false }
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(next).write(to: url, options: [.atomic, .completeFileProtection])
            book = next
            return true
        } catch {
            return false
        }
    }
}

struct PriceBookView: View {
    @EnvironmentObject private var prices: PriceStore
    @Environment(\.dismiss) private var dismiss
    let trade: Trade
    @State private var editing: SavedPrice?
    @State private var search = ""

    private var entries: [SavedPrice] {
        prices.book.prices(for: trade).filter {
            search.isEmpty || $0.name.localizedStandardContains(search)
        }
    }

    private var templates: [Trade.Service] {
        (trade.services + [Trade.Service("İşçilik", "iş")]).filter { service in
            search.isEmpty || ([service.name] + service.aliases).contains { $0.localizedStandardContains(search) }
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if !prices.readable {
                        Text("Fiyatlar okunamadı. Mevcut kayıtları korumak için değişiklikler durduruldu.")
                    } else {
                        Button { editing = SavedPrice(trade: trade) } label: {
                            Label("Yeni fiyat ekle", systemImage: "plus.circle.fill")
                        }
                        ForEach(entries) { entry in
                            Button { editing = entry } label: {
                                HStack {
                                    Text(entry.name).foregroundStyle(.primary)
                                    Spacer()
                                    Text(TL.money(TL.read(entry.price) ?? 0) + " / " + entry.unit)
                                        .monospacedDigit().font(.subheadline.weight(.medium))
                                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                                }
                            }
                        }
                        if !search.isEmpty && entries.isEmpty && templates.isEmpty { Text("Kayıt bulunamadı.").foregroundStyle(.secondary) }
                    }
                } header: {
                    Label(trade.title, systemImage: trade.icon)
                } footer: {
                    Text("Fiyat söylemezsen aynı iş alanı, hizmet ve birim için kayıtlı fiyat kullanılır. Fiyatların bu iPhone’da saklanır.")
                }

                if prices.readable && !templates.isEmpty {
                    Section("Hazır hizmetler") {
                        ForEach(templates) { service in
                            let row = LineItem(name: service.name, unit: service.unit)
                            let entry = prices.book.match(row, trade: trade)
                            Button {
                                editing = entry ?? SavedPrice(trade: trade, name: service.name, unit: service.unit)
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Label(service.name, systemImage: entry == nil ? "plus" : "checkmark.circle")
                                        if let alias = service.aliases.first {
                                            Text(alias).font(.caption).foregroundStyle(.secondary)
                                        }
                                    }
                                    Spacer()
                                    Text(service.unit).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }
            .searchable(text: $search, prompt: "Hizmet veya terim ara")
            .navigationTitle("Fiyatlarım")
            .toolbar { Button("Bitti") { dismiss() } }
            .sheet(item: $editing) { PriceForm(entry: $0) }
        }
    }
}

struct PriceForm: View {
    @EnvironmentObject private var prices: PriceStore
    @Environment(\.dismiss) private var dismiss
    @State var entry: SavedPrice
    @State private var deleting = false
    @State private var failed = false

    private var original: SavedPrice? { prices.book.entries.first { $0.id == entry.id } }
    private var duplicate: Bool {
        guard let saved = prices.book.match(entry.line, trade: entry.trade) else { return false }
        return saved.id != entry.id
    }

    private func commit(delete: Bool = false) {
        var next = prices.book
        if delete { next.delete(entry.id) }
        else if !next.save(entry) { return }
        if prices.write(next) { dismiss() } else { failed = true }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(entry.trade.title) {
                    TextField("Hizmet veya malzeme", text: $entry.name)
                    Picker("Birim", selection: $entry.unit) {
                        ForEach(LineItem.units, id: \.self) { Text($0).tag($0) }
                    }
                    LabeledContent("Birim fiyat (TL)") {
                        TextField("0,00", text: $entry.price).multilineTextAlignment(.trailing).keyboardType(.decimalPad)
                    }
                    if duplicate {
                        Text("Bu hizmet ve birim zaten kayıtlı. Fiyatlarım’dan mevcut kaydı düzenle.").foregroundStyle(.red)
                    } else if entry.name.count > 60 {
                        Text("En fazla 60 karakter yazabilirsin.").foregroundStyle(.red)
                    } else if !entry.price.isEmpty && entry.line.amount == nil {
                        Text("Geçerli bir birim fiyat gir.").foregroundStyle(.red)
                    }
                }
                if let original {
                    Section {
                        LabeledContent("Kayıtlı fiyat", value: TL.money(TL.read(original.price) ?? 0))
                        Button("Fiyatı sil", role: .destructive) { deleting = true }
                    } footer: {
                        Text("Değişiklikler eski tekliflerin tutarını etkilemez.")
                    }
                }
            }
            .navigationTitle(original == nil ? "Fiyat ekle" : "Fiyatı düzenle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Vazgeç") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kaydet") { commit() }.disabled(duplicate || !entry.isValid)
                }
            }
            .confirmationDialog("Kayıtlı fiyat silinsin mi?", isPresented: $deleting, titleVisibility: .visible) {
                Button("Sil", role: .destructive) { commit(delete: true) }
            }
            .alert("Fiyat kaydedilemedi", isPresented: $failed) {
                Button("Tamam", role: .cancel) {}
            } message: { Text("Mevcut fiyatların korunuyor. Cihazdaki boş alanı kontrol et.") }
        }
    }
}
