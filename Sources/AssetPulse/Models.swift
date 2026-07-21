import Foundation

enum TransactionKind: String, Codable, CaseIterable, Identifiable {
    case income
    case expense

    var id: String { rawValue }

    var title: String {
        switch self {
        case .income: "收入"
        case .expense: "支出"
        }
    }

    var icon: String {
        switch self {
        case .income: "arrow.down.left"
        case .expense: "arrow.up.right"
        }
    }

    var categories: [String] {
        switch self {
        case .income:
            ["工资", "奖金", "投资收益", "副业", "退款", "其他收入"]
        case .expense:
            ["餐饮", "居住", "交通", "购物", "娱乐", "医疗", "教育", "人情", "其他支出"]
        }
    }
}

struct LedgerTransaction: Identifiable, Codable, Hashable {
    let id: UUID
    var kind: TransactionKind
    var amount: Double
    var category: String
    var note: String
    var date: Date

    init(
        id: UUID = UUID(),
        kind: TransactionKind,
        amount: Double,
        category: String,
        note: String = "",
        date: Date = Date()
    ) {
        self.id = id
        self.kind = kind
        self.amount = amount
        self.category = category
        self.note = note
        self.date = date
    }

    var signedAmount: Double {
        kind == .income ? amount : -amount
    }
}

struct FinanceSnapshot: Codable, Equatable {
    var version: Int
    var monthlyIncome: Double
    var monthlyExpense: Double
    var balanceBase: Double
    var balanceAnchor: Date
    var currencyCode: String
    var transactions: [LedgerTransaction]

    init(
        version: Int = 1,
        monthlyIncome: Double = 0,
        monthlyExpense: Double = 0,
        balanceBase: Double = 0,
        balanceAnchor: Date = Date(),
        currencyCode: String = "CNY",
        transactions: [LedgerTransaction] = []
    ) {
        self.version = version
        self.monthlyIncome = monthlyIncome
        self.monthlyExpense = monthlyExpense
        self.balanceBase = balanceBase
        self.balanceAnchor = balanceAnchor
        self.currencyCode = currencyCode
        self.transactions = transactions
    }
}

struct ProjectionPoint: Identifiable {
    let date: Date
    let balance: Double

    var id: Date { date }
}

struct MonthlyLedgerSummary {
    var income: Double = 0
    var expense: Double = 0

    var net: Double { income - expense }
}

enum FinancialEngine {
    static func recurringAccrual(
        from startDate: Date,
        to endDate: Date,
        monthlyIncome: Double,
        monthlyExpense: Double,
        calendar: Calendar = .autoupdatingCurrent
    ) -> Double {
        guard endDate > startDate else { return 0 }

        let netMonthly = monthlyIncome - monthlyExpense
        guard netMonthly != 0 else { return 0 }

        var cursor = startDate
        var total = 0.0

        while cursor < endDate {
            guard let month = calendar.dateInterval(of: .month, for: cursor) else { break }
            let segmentEnd = min(endDate, month.end)
            let segmentDuration = segmentEnd.timeIntervalSince(cursor)
            total += netMonthly * (segmentDuration / month.duration)
            cursor = segmentEnd
        }

        return total
    }

    static func balance(
        for snapshot: FinanceSnapshot,
        at date: Date,
        calendar: Calendar = .autoupdatingCurrent
    ) -> Double {
        snapshot.balanceBase + recurringAccrual(
            from: snapshot.balanceAnchor,
            to: date,
            monthlyIncome: snapshot.monthlyIncome,
            monthlyExpense: snapshot.monthlyExpense,
            calendar: calendar
        )
    }

    static func secondsInMonth(containing date: Date, calendar: Calendar = .autoupdatingCurrent) -> Double {
        calendar.dateInterval(of: .month, for: date)?.duration ?? 1
    }

    static func monthProgress(at date: Date, calendar: Calendar = .autoupdatingCurrent) -> Double {
        guard let month = calendar.dateInterval(of: .month, for: date) else { return 0 }
        return min(max(date.timeIntervalSince(month.start) / month.duration, 0), 1)
    }

    static func projections(
        for snapshot: FinanceSnapshot,
        at date: Date,
        months: Int = 6,
        calendar: Calendar = .autoupdatingCurrent
    ) -> [ProjectionPoint] {
        let currentBalance = balance(for: snapshot, at: date, calendar: calendar)
        return (0...months).compactMap { offset in
            guard let futureDate = calendar.date(byAdding: .month, value: offset, to: date) else { return nil }
            let change = recurringAccrual(
                from: date,
                to: futureDate,
                monthlyIncome: snapshot.monthlyIncome,
                monthlyExpense: snapshot.monthlyExpense,
                calendar: calendar
            )
            return ProjectionPoint(date: futureDate, balance: currentBalance + change)
        }
    }
}
