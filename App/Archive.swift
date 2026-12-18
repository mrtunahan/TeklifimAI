import Foundation
import SwiftUI

@MainActor
final class Archive: ObservableObject {
    @Published private(set) var quotes: [Quote] = []
    @Published var error: String?
    private let file = URL.applicationSupportDirectory.appending(path: "Teklifler.json")
    private var readable = true

    init() {
        guard FileManager.default.fileExists(atPath: file.path) else { return }
        do {
            quotes = try JSONDecoder().decode([Quote].self, from: Data(contentsOf: file))
        } catch {
            readable = false
            self.error = "Kayıtlı teklifler okunamadı. Verileri korumak için yeni kayıt durduruldu."
        }
    }

    @discardableResult
    func save(_ quote: Quote) -> Bool {
        var normalized = quote
        normalized.customer = CustomerHistory.clean(quote.customer)
        return update([normalized] + quotes.filter { $0.id != normalized.id })
    }

    func setStatus(_ status: QuoteStatus, for id: UUID) {
        guard let index = quotes.firstIndex(where: { $0.id == id }), quotes[index].status != status else { return }
        var next = quotes
        next[index].status = status
        _ = update(next)
    }

    func delete(_ quote: Quote) {
        _ = update(quotes.filter { $0.id != quote.id })
    }

    private func update(_ next: [Quote]) -> Bool {
        guard readable else {
            error = "Teklif arşivi açılamadı. Mevcut kayıtların üzerine yazılmadı."
            return false
        }
        do {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(next).write(to: file, options: [.atomic, .completeFileProtection])
            quotes = next
            return true
        } catch {
            self.error = "Değişiklikler kaydedilemedi. Cihazdaki boş alanı kontrol et."
            return false
        }
    }
}
