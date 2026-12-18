import AVFoundation
import SwiftUI

@main
struct TeklifimAIApp: App {
    @StateObject private var archive = Archive()
    @StateObject private var prices = PriceStore()
    @StateObject private var brand = BrandProfile()

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environmentObject(archive)
                .environmentObject(archive.reminders)
                .environmentObject(prices)
                .environmentObject(brand)
                .environment(\.locale, Locale(identifier: "tr_TR"))
        }
    }
}

enum Brand {
    static let pine = Color(red: 0.015, green: 0.23, blue: 0.21)
    static let mint = Color(red: 0.56, green: 0.95, blue: 0.77)
    static let surface = Color(uiColor: .secondarySystemGroupedBackground)
    static let background = Color(uiColor: .systemGroupedBackground)
}

struct Draft: Identifiable {
    var quote: Quote
    var transcript = ""
    var warnings: [String] = []
    var id: UUID { quote.id }
}

struct HomeView: View {
    @EnvironmentObject private var archive: Archive
    @EnvironmentObject private var reminders: ReminderCenter
    @Environment(\.scenePhase) private var scene
    @AppStorage("trade") private var trade: Trade = .electrical
    @AppStorage("business") private var business = ""
    @AppStorage("contact") private var contact = ""
    @AppStorage("speechDeviceOnly") private var deviceOnly = false
    @StateObject private var speech = SpeechCapture()
    @State private var draft: Draft?
    @State private var textInput = false
    @State private var submittedText: String?
    @EnvironmentObject private var prices: PriceStore
    @State private var showPrices = false
    @State private var settings = false
    @EnvironmentObject private var brand: BrandProfile

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    header
                    recordingCard
                    HStack(spacing: 12) {
                        alternateAction("Metinle gir", icon: "keyboard") { textInput = true }
                        alternateAction("Elle ekle", icon: "plus") {
                            open(Draft(quote: Quote(trade: trade, items: [LineItem()])))
                        }
                    }
                    .disabled(speech.phase != .idle)
                    Button { showPrices = true } label: {
                        HStack {
                            Label("Fiyatlarım", systemImage: "tag.fill").font(.subheadline.bold())
                            Spacer()
                            Text("\(trade.title) · \(prices.book.prices(for: trade).count)")
                                .foregroundStyle(.secondary).font(.subheadline)
                            Image(systemName: "chevron.right").font(.caption)
                        }
                        .padding(16).background(Brand.surface, in: RoundedRectangle(cornerRadius: 18))
                    }
                    .disabled(speech.phase != .idle)
                    NavigationLink {
                        ArchiveView()
                    } label: {
                        HStack {
                            Label("Müşteriler ve teklifler", systemImage: "person.2.fill").font(.subheadline.bold())
                            Spacer()
                            let pending = archive.quotes.filter { $0.status == .pending }.count
                            if pending > 0 {
                                Text("\(pending) beklemede").foregroundStyle(.secondary).font(.caption)
                            }
                            Image(systemName: "chevron.right").font(.caption)
                        }
                        .padding(16).background(Brand.surface, in: RoundedRectangle(cornerRadius: 18))
                    }
                    .disabled(speech.phase != .idle)
                    NavigationLink {
                        ReportsView()
                    } label: {
                        HStack {
                            Label("Raporlar", systemImage: "chart.bar.fill").font(.subheadline.bold())
                            Spacer()
                            Text("Aylık özet").foregroundStyle(.secondary).font(.caption)
                            Image(systemName: "chevron.right").font(.caption)
                        }
                        .padding(16).background(Brand.surface, in: RoundedRectangle(cornerRadius: 18))
                    }
                    .disabled(speech.phase != .idle)
                    NavigationLink {
                        CollectionsView()
                    } label: {
                        HStack {
                            Label("Tahsilatlar", systemImage: "banknote.fill").font(.subheadline.bold())
                            Spacer()
                            let late = archive.quotes.filter { $0.openDue?.state(at: reminders.now) == .late }.count
                            Text(late > 0 ? "\(late) geciken ödeme" : "Ödemeler ve vadeler")
                                .foregroundStyle(late > 0 ? Color.red : Color.secondary).font(.caption)
                            Image(systemName: "chevron.right").font(.caption)
                        }
                        .padding(16).background(Brand.surface, in: RoundedRectangle(cornerRadius: 18))
                    }
                    .disabled(speech.phase != .idle)
                    if let message = speech.message {
                        Label(message, systemImage: "info.circle").font(.callout).foregroundStyle(.secondary)
                    }
                    if archive.quotes.isEmpty {
                        sample
                    } else {
                        recent
                    }
                }
                .padding(20)
            }
            .background(Brand.background)
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: $reminders.selection) { PaymentSheet(quoteID: $0.id) }
            .sheet(item: $draft) { QuoteEditor(draft: $0) }
            .sheet(isPresented: $textInput, onDismiss: {
                if let submittedText {
                    self.submittedText = nil
                    makeQuote(submittedText)
                }
            }) {
                TextEntry(trade: trade) { text in
                    submittedText = text
                    textInput = false
                }
            }
            .sheet(isPresented: $showPrices) { PriceBookView(trade: trade) }
            .sheet(isPresented: $settings) { BusinessSettings(deviceOnly: $deviceOnly) }
            .alert("Teklif arşivi", isPresented: Binding(get: {
                archive.error != nil && draft == nil
            }, set: { if !$0 { archive.error = nil } })) {
                Button("Tamam", role: .cancel) {}
            } message: { Text(archive.error ?? "") }
            .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)) { _ in
                if speech.phase == .recording { speech.stop() }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
                archive.refreshReminders()
            }
            .onChange(of: scene, initial: true) { _, value in
                if value == .active { archive.refreshReminders() }
                if value == .background { speech.cancel() }
            }
        }
    }

    private var header: some View {
        HStack(spacing: 9) {
            Image(systemName: "waveform")
                .font(.headline.bold()).foregroundStyle(Brand.mint)
                .frame(width: 36, height: 36).background(Brand.pine, in: RoundedRectangle(cornerRadius: 12))
            Text("Teklifim AI").font(.title2.bold())
            Spacer()
            Button { settings = true } label: {
                Image(systemName: "person.crop.circle").font(.title).frame(width: 44, height: 44)
            }
            .accessibilityLabel("İşletme bilgilerim")
            .disabled(speech.phase != .idle)
        }
    }

    private var recordingCard: some View {
        VStack(spacing: 18) {
            Menu {
                Picker("İş alanı", selection: $trade) {
                    ForEach(Trade.allCases) { value in
                        Label(value.title, systemImage: value.icon).tag(value)
                    }
                }
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: trade.icon)
                    Text(trade.title)
                    Image(systemName: "chevron.down").font(.caption.bold())
                }
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 16).frame(minHeight: 44)
                .background(.white.opacity(0.12), in: Capsule())
            }
            .disabled(speech.phase != .idle)
            Button {
                if speech.phase == .recording {
                    speech.stop()
                } else {
                    speech.start(trade: trade, deviceOnly: deviceOnly, onResult: makeQuote)
                }
            } label: {
                VStack(spacing: 18) {
                    ZStack {
                        Circle().fill(Brand.mint.opacity(0.07)).frame(width: 144, height: 144)
                        Circle().fill(Brand.mint.opacity(0.14)).frame(width: 120, height: 120)
                        Circle().fill(Brand.mint).frame(width: 96, height: 96)
                        if speech.phase == .requesting || speech.phase == .finishing {
                            ProgressView().tint(Brand.pine)
                        } else {
                            Image(systemName: speech.phase == .recording ? "stop.fill" : "mic.fill")
                                .font(.system(size: 38, weight: .semibold))
                                .foregroundStyle(Brand.pine)
                        }
                    }
                    Text(recordingTitle).font(.title2.bold())
                }
            }
            .buttonStyle(.plain)
            .disabled(speech.phase == .requesting || speech.phase == .finishing)
            if speech.phase == .idle {
                Text(prices.book.prices(for: trade).isEmpty ? "İşi, miktarı ve birim fiyatı söyle." : "Kayıtlı fiyatları tekrar söylemene gerek yok.")
                    .font(.subheadline).foregroundStyle(Brand.mint)
            } else {
                if let route = speech.route {
                    Text(route == .device ? "Apple Speech · iPhone’da" : "Apple Speech · Çevrimiçi")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Brand.mint)
                }
                Text(speech.transcript.isEmpty ? trade.spokenExample : speech.transcript)
                    .font(.callout).foregroundStyle(Brand.mint).lineLimit(5)
                Button("Vazgeç", role: .cancel) { speech.cancel() }.padding(.vertical, 5)
            }
        }
        .foregroundStyle(.white)
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 16).padding(.vertical, 24)
        .background(LinearGradient(colors: [Brand.pine, Color(red: 0.02, green: 0.32, blue: 0.28)],
                                   startPoint: .bottomLeading, endPoint: .topTrailing),
                    in: RoundedRectangle(cornerRadius: 30, style: .continuous))
    }

    private var recordingTitle: String {
        switch speech.phase {
        case .idle: "Sesle teklif hazırla"
        case .requesting: "Mikrofon hazırlanıyor"
        case .recording: "Bitir ve düzenle"
        case .finishing: "Teklif hazırlanıyor"
        }
    }

    private func alternateAction(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.subheadline.bold()).frame(maxWidth: .infinity, minHeight: 56)
                .background(Brand.surface, in: RoundedRectangle(cornerRadius: 18))
        }
    }

    private var sample: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Böyle söyleyebilirsin", systemImage: "text.quote").font(.headline)
            Text("“\(trade.spokenExample)”").font(.callout).foregroundStyle(.secondary)
            Button("Bu örnekle dene") { makeQuote(trade.spokenExample) }
                .font(.subheadline.bold()).disabled(speech.phase != .idle)
        }
        .padding(18).frame(maxWidth: .infinity, alignment: .leading)
        .background(Brand.surface, in: RoundedRectangle(cornerRadius: 20))
    }

    private var recent: some View {
        VStack(spacing: 12) {
            HStack {
                Text("Son teklifler").font(.headline)
                Spacer()
                NavigationLink("Tümü") { ArchiveView(showCustomers: false) }.font(.subheadline.bold())
            }
            ForEach(archive.quotes.prefix(3)) { quote in
                QuoteRow(quote: quote) { draft = Draft(quote: quote) }
                    .padding(14)
                    .background(Brand.surface, in: RoundedRectangle(cornerRadius: 16))
            }
        }
        .disabled(speech.phase != .idle)
    }

    private func makeQuote(_ text: String) {
        let result = QuoteParser.parse(text, trade: trade, prices: prices.book)
        open(Draft(quote: result.quote, transcript: text, warnings: result.unparsed))
    }

    private func open(_ value: Draft) {
        var next = value
        next.quote.business = business
        next.quote.contact = contact
        next.quote.design = brand.design.unsigned
        draft = next
    }
}

private struct TextEntry: View {
    @Environment(\.dismiss) private var dismiss
    let trade: Trade
    let submit: (String) -> Void
    @State private var input = ""
    @FocusState private var typing: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section("İş ve birim fiyatlar") {
                    TextField("Kalemleri virgülle ayır", text: $input, axis: .vertical)
                        .lineLimit(4...10).focused($typing)
                }
                Section("Konuşma örneği") {
                    Text(trade.spokenExample).foregroundStyle(.secondary)
                    Button("Bu cümleyi kullan") { input = trade.spokenExample }
                }
                Section("Örnek") {
                    Text(trade.example).foregroundStyle(.secondary)
                    Button("Örneği kullan") { input = trade.example }
                }
            }
            .navigationTitle("Metinle teklif")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Vazgeç") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Düzenle") { submit(input) }
                        .disabled(input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || input.count > 3000)
                }
            }
            .onAppear { typing = true }
        }
    }
}

private struct BusinessSettings: View {
    @Binding var deviceOnly: Bool
    @EnvironmentObject private var brand: BrandProfile
    @State private var showDesign = false
    @Environment(\.dismiss) private var dismiss
    @AppStorage("business") private var business = ""
    @AppStorage("contact") private var contact = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Ad veya işletme adı", text: $business).textContentType(.organizationName)
                    TextField("Telefon veya e-posta", text: $contact)
                } footer: { Text("Bu bilgiler yeni tekliflere eklenir. Mevcut teklifler değişmez.") }
                Section("Teklif tasarımı") {
                    Button { showDesign = true } label: {
                        LabeledContent("Logo ve PDF şablonu", value: brand.design.template.title)
                    }
                }
                Section {
                    Toggle("Yalnızca iPhone’da", isOn: $deviceOnly)
                } header: {
                    Text("Apple Speech · Türkçe")
                } footer: {
                    Text(deviceOnly
                         ? "Ses cihazdan çıkmaz. Bu iPhone yerel Türkçe tanımayı desteklemiyorsa metinle teklif hazırlayabilirsin."
                         : "Önce iPhone’da tanıma kullanılır. Yerel destek yoksa Apple konuşmayı sunucularında işleyebilir.")
                }
                Section("Gizlilik") {
                    Text("Tekliflerin bu cihazda saklanır. Uygulama ses kaydını saklamaz.")
                    Text("Hazırlanan PDF bir fiyat teklifidir. Resmî fatura yerine geçmez.")
                }
            }
            .sheet(isPresented: $showDesign) {
                DesignEditor(design: brand.design, profile: true, apply: brand.save)
            }
            .navigationTitle("İşletmem")
            .toolbar { Button("Bitti") { dismiss() } }
        }
    }
}
