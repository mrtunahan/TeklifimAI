import Foundation

struct QuotePayment: Codable, Equatable, Identifiable {
    enum Kind: String, Codable, CaseIterable, Identifiable {
        case deposit, partial
        var id: Self { self }
        var title: String { self == .deposit ? "Kapora" : "Kısmi ödeme" }
    }

    var id = UUID()
    var kind: Kind
    var amount: Decimal
    var date: Date
    var note = ""
}

enum PaymentError: Error, Equatable {
    case notApproved, invalidAmount, invalidDate, aboveBalance, missingRecord, duplicate, invalidTotal, hasPayments

    var message: String {
        switch self {
        case .notApproved: "Yalnızca onaylanan tekliflere ödeme ekleyebilirsin."
        case .invalidAmount: "Sıfırdan büyük bir tutar gir. En fazla iki ondalık basamak kullan."
        case .invalidDate: "Ödeme tarihi bugünden sonra olamaz."
        case .aboveBalance: "Ödeme kalan tutarı aşamaz."
        case .missingRecord: "Ödeme kaydı bulunamadı. Teklifi yeniden aç."
        case .duplicate: "Bu ödeme zaten kayıtlı."
        case .invalidTotal: "Teklif toplamı tahsil edilen tutardan az olamaz."
        case .hasPayments: "Bu teklifin ödeme kayıtları var. Durumu değiştirmeden veya teklifi silmeden önce Tahsilatlar bölümünden kayıtları kontrol et ve kaldır."
        }
    }
}

extension Quote {
    var payments: [QuotePayment] { recordedPayments ?? [] }
    var collected: Decimal { payments.reduce(Decimal.zero) { $0 + $1.amount } }
    var remaining: Decimal? { totals.map { $0.total - collected } }

    var paymentConflict: PaymentError? {
        guard !payments.isEmpty else { return nil }
        guard status == .approved else { return .hasPayments }
        guard let remaining, remaining >= 0 else { return .invalidTotal }
        return nil
    }

    func availableForPayment(editing id: UUID?) -> Decimal? {
        guard status == .approved, let remaining else { return nil }
        guard let id else { return remaining }
        return payments.first(where: { $0.id == id }).map { remaining + $0.amount }
    }

    mutating func recordPayment(_ payment: QuotePayment, editing: Bool = false, today: Date = Date()) throws {
        guard status == .approved else { throw PaymentError.notApproved }
        guard !payment.amount.isNaN, payment.amount > 0, payment.amount == TL.round(payment.amount) else {
            throw PaymentError.invalidAmount
        }
        guard Calendar.current.compare(payment.date, to: today, toGranularity: .day) != .orderedDescending else {
            throw PaymentError.invalidDate
        }
        var next = payments
        let index = next.firstIndex { $0.id == payment.id }
        if editing && index == nil { throw PaymentError.missingRecord }
        if !editing && index != nil { throw PaymentError.duplicate }
        guard let available = availableForPayment(editing: editing ? payment.id : nil) else {
            throw PaymentError.invalidTotal
        }
        guard payment.amount <= available else { throw PaymentError.aboveBalance }
        if let index { next[index] = payment } else { next.insert(payment, at: 0) }
        recordedPayments = next
    }

    mutating func removePayment(_ id: UUID) throws {
        var next = payments
        guard let index = next.firstIndex(where: { $0.id == id }) else { throw PaymentError.missingRecord }
        next.remove(at: index)
        recordedPayments = next.isEmpty ? nil : next
    }
}

/// All-time totals on approved quotes only. Quote status and payments are separate.
struct CollectionSummary {
    private(set) var quotes: [Quote] = []
    private(set) var total: Decimal = 0
    private(set) var collected: Decimal = 0
    var remaining: Decimal { total - collected }

    init(_ records: [Quote]) {
        for q in records where q.status == .approved {
            guard let amount = q.totals?.total else { continue }
            quotes.append(q)
            total += amount
            collected += q.collected
        }
        quotes.sort { $0.date > $1.date }
    }
}
