import Foundation

/// A local Gregorian month. Comparisons and month steps do not depend on day length.
struct ReportMonth: Hashable, Comparable {
    private let index: Int
    var year: Int { index / 12 }
    var month: Int { index % 12 + 1 }

    init(_ date: Date, timeZone: TimeZone = .current) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        index = calendar.component(.year, from: date) * 12 + calendar.component(.month, from: date) - 1
    }

    private init(index: Int) { self.index = index }
    func adding(_ months: Int) -> Self { Self(index: index + months) }
    static func < (lhs: Self, rhs: Self) -> Bool { lhs.index < rhs.index }
}

struct MonthlyReport {
    struct Totals {
        private(set) var count = 0
        private(set) var amount: Decimal = 0
        private(set) var missing = 0

        fileprivate mutating func record(_ amount: Decimal?) {
            count += 1
            if let amount { self.amount += amount } else { missing += 1 }
        }
    }

    let quotes: [Quote]
    private(set) var total = Totals()
    private var statuses: [QuoteStatus: Totals] = [:]

    init(_ quotes: [Quote]) {
        self.quotes = quotes
        for quote in quotes {
            let amount = quote.totals?.total
            total.record(amount)
            statuses[quote.status, default: Totals()].record(amount)
        }
    }

    subscript(status: QuoteStatus) -> Totals { statuses[status] ?? Totals() }

    // Approved / all quotes, rounded to one decimal place, including pending in the denominator.
    var approvalPercent: Double? {
        guard total.count > 0 else { return nil }
        let tenths = (self[.approved].count * 1000 + total.count / 2) / total.count
        return Double(tenths) / 10
    }
}

struct QuoteReports {
    private let reports: [ReportMonth: MonthlyReport]

    init(_ quotes: [Quote], timeZone: TimeZone = .current) {
        // A decision changes the original quote's month even if it is made later.
        reports = Dictionary(grouping: quotes) { ReportMonth($0.date, timeZone: timeZone) }
            .mapValues(MonthlyReport.init)
    }

    subscript(month: ReportMonth) -> MonthlyReport { reports[month] ?? MonthlyReport([]) }
    var months: [ReportMonth] { reports.keys.sorted(by: >) }

    func sixMonths(including selection: ReportMonth, current: ReportMonth) -> [ReportMonth] {
        let end = selection < current.adding(-5) ? selection : max(current, selection)
        return (-5...0).map { end.adding($0) }
    }
}
