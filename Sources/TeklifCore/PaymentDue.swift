import Foundation

/// Store the agreed civil day, independent of time zone and quote validity.
struct PaymentDay: Codable, Equatable {
    let year: Int
    let month: Int
    let day: Int

    init(_ date: Date, calendar: Calendar) {
        year = calendar.component(.year, from: date)
        month = calendar.component(.month, from: date)
        day = calendar.component(.day, from: date)
    }

    func date(in calendar: Calendar) -> Date? {
        calendar.date(from: DateComponents(year: year, month: month, day: day))
    }

    var key: String { "\(year)-\(month)-\(day)" }
}

enum DueState: CaseIterable {
    case late, today, soon, later
    var title: String {
        switch self {
        case .late: "Geciken"
        case .today: "Bugün"
        case .soon: "Yaklaşan"
        case .later: "İleri tarihli"
        }
    }
}

struct PaymentDue: Codable, Equatable {
    let day: PaymentDay
    let minute: Int?
    // A late entry gets one fixed follow-up, never a rolling daily reminder.
    private let followUp: PaymentDay?

    static var calendar: Calendar {
        var value = Calendar(identifier: .gregorian)
        value.timeZone = .current
        return value
    }

    init(date: Date, minute: Int?, now: Date = Date(), calendar: Calendar = Self.calendar) {
        day = PaymentDay(date, calendar: calendar)
        self.minute = minute
        let start = calendar.startOfDay(for: date)
        guard let minute, let tomorrow = calendar.date(byAdding: .day, value: 1, to: start),
              let last = Self.at(minute, on: tomorrow, calendar: calendar), last <= now,
              let next = calendar.nextDate(after: now, matching: DateComponents(hour: minute / 60, minute: minute % 60),
                                           matchingPolicy: .nextTime) else {
            followUp = nil
            return
        }
        followUp = PaymentDay(next, calendar: calendar)
    }

    private static func at(_ minute: Int, on date: Date, calendar: Calendar) -> Date? {
        guard (0..<1440).contains(minute) else { return nil }
        return calendar.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: date)
    }

    func daysLeft(at now: Date, calendar: Calendar = Self.calendar) -> Int {
        guard let date = day.date(in: calendar) else { return 0 }
        return calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: date).day ?? 0
    }

    func state(at now: Date, calendar: Calendar = Self.calendar) -> DueState {
        switch daysLeft(at: now, calendar: calendar) {
        case ..<0: .late
        case 0: .today
        case 1...7: .soon
        default: .later
        }
    }

    func label(at now: Date) -> String {
        let days = daysLeft(at: now)
        if days < 0 { return "\(-days) gün gecikti" }
        if days == 0 { return "Vade bugün" }
        return days == 1 ? "Vade yarın" : "\(days) gün kaldı"
    }

    func alerts(for id: UUID, after now: Date, calendar: Calendar = Self.calendar) -> [PaymentAlert] {
        guard let minute, let start = day.date(in: calendar) else { return [] }
        return PaymentAlert.Stage.allCases.compactMap { stage in
            let ordinary = calendar.date(byAdding: .day, value: stage.rawValue, to: start)
            let target = stage == .late ? (followUp?.date(in: calendar) ?? ordinary) : ordinary
            guard let target, let fire = Self.at(minute, on: target, calendar: calendar), fire > now else { return nil }
            let key = "\(day.key).\(PaymentDay(fire, calendar: calendar).key).\(minute)"
            return PaymentAlert(quoteID: id, stage: stage, fire: fire, key: key)
        }
    }
}

extension Quote {
    var openDue: PaymentDue? {
        guard let paymentDue, status == .approved, let remaining, remaining > 0 else { return nil }
        return paymentDue
    }
}

struct PaymentAlert: Identifiable, Equatable {
    enum Stage: Int, CaseIterable {
        case tomorrow = -1, today = 0, late = 1

        var title: String {
            switch self {
            case .tomorrow: "Ödeme vadesi yarın"
            case .today: "Ödeme vadesi bugün"
            case .late: "Ödeme gecikti"
            }
        }
    }

    static let prefix = "payment."
    let quoteID: UUID
    let stage: Stage
    let fire: Date
    let key: String
    var id: String { Self.prefix + quoteID.uuidString + "." + key }
    var body: String { "TK-\(quoteID.uuidString.prefix(8)) numaralı teklifin kalan tutarını kontrol et." }

    static func upcoming(_ records: [Quote], now: Date, calendar: Calendar = PaymentDue.calendar) -> [Self] {
        var alerts: [PaymentAlert] = []
        for q in records {
            guard let due = q.openDue else { continue }
            alerts.append(contentsOf: due.alerts(for: q.id, after: now, calendar: calendar))
        }
        return alerts.sorted { left, right in
            if left.fire == right.fire { return left.id < right.id }
            return left.fire < right.fire
        }
    }
}
