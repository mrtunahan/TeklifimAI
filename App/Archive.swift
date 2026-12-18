import Foundation
import SwiftUI

@MainActor
final class Archive: ObservableObject {
    @Published private(set) var quotes: [Quote] = []
    @Published var error: String?
    private let file = URL.applicationSupportDirectory.appending(path: "Teklifler.json")
    let reminders = ReminderCenter()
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

    func refreshReminders() {
        if readable { reminders.refresh(quotes) }
    }

    @discardableResult
    func save(_ quote: Quote) -> Bool {
        var normalized = quote
        normalized.customer = CustomerHistory.clean(quote.customer)
        // An open editor must never overwrite a payment entered from the history screen.
        if let current = quotes.first(where: { $0.id == quote.id }) {
            normalized.recordedPayments = current.recordedPayments
            normalized.paymentDue = current.paymentDue
        }
        if normalized.status != .approved { normalized.paymentDue = nil }
        if let problem = normalized.paymentConflict { error = problem.message; return false }
        return update([normalized] + quotes.filter { $0.id != normalized.id })
    }

    func setStatus(_ status: QuoteStatus, for id: UUID) {
        guard let index = quotes.firstIndex(where: { $0.id == id }), quotes[index].status != status else { return }
        var next = quotes
        next[index].status = status
        if status != .approved { next[index].paymentDue = nil }
        if let problem = next[index].paymentConflict { error = problem.message; return }
        _ = update(next)
    }

    func changePayment(on id: UUID, _ change: (inout Quote) throws -> Void) throws {
        guard let index = quotes.firstIndex(where: { $0.id == id }) else { throw PaymentError.missingRecord }
        var next = quotes
        try change(&next[index])
        if let problem = next[index].paymentConflict { throw problem }
        guard update(next) else { throw CocoaError(.fileWriteUnknown) }
    }

    func delete(_ quote: Quote) {
        if quotes.contains(where: { $0.id == quote.id && !$0.payments.isEmpty }) {
            error = PaymentError.hasPayments.message
            return
        }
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
            refreshReminders()
            return true
        } catch {
            self.error = "Değişiklikler kaydedilemedi. Cihazdaki boş alanı kontrol et."
            return false
        }
    }
}
