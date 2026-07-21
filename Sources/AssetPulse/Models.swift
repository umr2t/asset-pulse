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
            ["餐饮", "居住", "购房", "交通", "购物", "娱乐", "医疗", "教育", "人情", "大额计划", "其他支出"]
        }
    }
}

enum ScheduleRecurrence: String, Codable, CaseIterable, Identifiable {
    case once
    case daily
    case weekly
    case monthly
    case yearly

    var id: String { rawValue }

    var title: String {
        switch self {
        case .once: "单次"
        case .daily: "每天"
        case .weekly: "每周"
        case .monthly: "每月"
        case .yearly: "每年"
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
    var isScheduled: Bool
    var scheduleRecurrence: ScheduleRecurrence
    var scheduleWeekdays: [Int]

    init(
        id: UUID = UUID(),
        kind: TransactionKind,
        amount: Double,
        category: String,
        note: String = "",
        date: Date = Date(),
        isScheduled: Bool = false,
        scheduleRecurrence: ScheduleRecurrence = .once,
        scheduleWeekdays: [Int] = []
    ) {
        self.id = id
        self.kind = kind
        self.amount = amount
        self.category = category
        self.note = note
        self.date = date
        self.isScheduled = isScheduled
        self.scheduleRecurrence = scheduleRecurrence
        self.scheduleWeekdays = Array(Set(scheduleWeekdays.filter { (1...7).contains($0) })).sorted()
    }

    var signedAmount: Double {
        kind == .income ? amount : -amount
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case kind
        case amount
        case category
        case note
        case date
        case isScheduled
        case scheduleRecurrence
        case scheduleWeekdays
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        kind = try container.decode(TransactionKind.self, forKey: .kind)
        amount = try container.decode(Double.self, forKey: .amount)
        category = try container.decode(String.self, forKey: .category)
        note = try container.decodeIfPresent(String.self, forKey: .note) ?? ""
        date = try container.decode(Date.self, forKey: .date)
        isScheduled = try container.decodeIfPresent(Bool.self, forKey: .isScheduled) ?? false
        scheduleRecurrence = try container.decodeIfPresent(
            ScheduleRecurrence.self,
            forKey: .scheduleRecurrence
        ) ?? .once
        scheduleWeekdays = Array(Set(
            (try container.decodeIfPresent([Int].self, forKey: .scheduleWeekdays) ?? [])
                .filter { (1...7).contains($0) }
        )).sorted()
    }
}

struct FinanceSnapshot: Codable, Equatable {
    var version: Int
    var monthlyIncome: Double
    var monthlyExpense: Double
    var annualReturnRate: Double
    var savingsBase: Double
    var debtBase: Double
    var balanceAnchor: Date
    var currencyCode: String
    var transactions: [LedgerTransaction]

    init(
        version: Int = 5,
        monthlyIncome: Double = 0,
        monthlyExpense: Double = 0,
        annualReturnRate: Double = 0,
        savingsBase: Double = 0,
        debtBase: Double = 0,
        balanceAnchor: Date = Date(),
        currencyCode: String = "CNY",
        transactions: [LedgerTransaction] = []
    ) {
        self.version = version
        self.monthlyIncome = monthlyIncome
        self.monthlyExpense = monthlyExpense
        self.annualReturnRate = annualReturnRate
        self.savingsBase = savingsBase
        self.debtBase = max(debtBase, 0)
        self.balanceAnchor = balanceAnchor
        self.currencyCode = currencyCode
        self.transactions = transactions
    }

    private enum CodingKeys: String, CodingKey {
        case version
        case monthlyIncome
        case monthlyExpense
        case annualReturnRate
        case savingsBase
        case debtBase
        case legacyBalanceBase = "balanceBase"
        case balanceAnchor
        case currencyCode
        case transactions
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        version = 5
        monthlyIncome = try container.decode(Double.self, forKey: .monthlyIncome)
        monthlyExpense = try container.decode(Double.self, forKey: .monthlyExpense)
        annualReturnRate = min(
            max(try container.decodeIfPresent(Double.self, forKey: .annualReturnRate) ?? 0, -0.99),
            10
        )
        if let storedSavings = try container.decodeIfPresent(Double.self, forKey: .savingsBase) {
            savingsBase = storedSavings
            debtBase = max(try container.decodeIfPresent(Double.self, forKey: .debtBase) ?? 0, 0)
        } else {
            let legacyBalance = try container.decodeIfPresent(Double.self, forKey: .legacyBalanceBase) ?? 0
            savingsBase = max(legacyBalance, 0)
            debtBase = max(-legacyBalance, 0)
        }
        balanceAnchor = try container.decode(Date.self, forKey: .balanceAnchor)
        currencyCode = try container.decode(String.self, forKey: .currencyCode)
        transactions = try container.decodeIfPresent([LedgerTransaction].self, forKey: .transactions) ?? []
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(5, forKey: .version)
        try container.encode(monthlyIncome, forKey: .monthlyIncome)
        try container.encode(monthlyExpense, forKey: .monthlyExpense)
        try container.encode(annualReturnRate, forKey: .annualReturnRate)
        try container.encode(savingsBase, forKey: .savingsBase)
        try container.encode(debtBase, forKey: .debtBase)
        try container.encode(balanceAnchor, forKey: .balanceAnchor)
        try container.encode(currencyCode, forKey: .currencyCode)
        try container.encode(transactions, forKey: .transactions)
    }
}

extension FinanceSnapshot {
    static func tutorialSample(
        at date: Date,
        calendar: Calendar = .autoupdatingCurrent
    ) -> FinanceSnapshot {
        func shifted(days: Int, hours: Int = 0) -> Date {
            let day = calendar.date(byAdding: .day, value: days, to: date) ?? date
            return calendar.date(byAdding: .hour, value: hours, to: day) ?? day
        }

        let weeklyStart = shifted(days: 2, hours: 1)
        let transactions = [
            LedgerTransaction(
                kind: .expense,
                amount: 18,
                category: "餐饮",
                note: "咖啡",
                date: shifted(days: -3)
            ),
            LedgerTransaction(
                kind: .expense,
                amount: 368,
                category: "购物",
                note: "生活用品",
                date: shifted(days: -1, hours: -2)
            ),
            LedgerTransaction(
                kind: .expense,
                amount: 18,
                category: "餐饮",
                note: "咖啡",
                date: shifted(days: -10)
            ),
            LedgerTransaction(
                kind: .income,
                amount: 4_200,
                category: "副业",
                note: "设计项目结款",
                date: shifted(days: -12)
            ),
            LedgerTransaction(
                kind: .expense,
                amount: 18,
                category: "餐饮",
                note: "咖啡",
                date: shifted(days: -17)
            ),
            LedgerTransaction(
                kind: .expense,
                amount: 5_500,
                category: "居住",
                note: "房租",
                date: shifted(days: 5, hours: 1),
                isScheduled: true,
                scheduleRecurrence: .monthly
            ),
            LedgerTransaction(
                kind: .expense,
                amount: 120,
                category: "交通",
                note: "通勤",
                date: weeklyStart,
                isScheduled: true,
                scheduleRecurrence: .weekly,
                scheduleWeekdays: [calendar.component(.weekday, from: weeklyStart)]
            ),
            LedgerTransaction(
                kind: .expense,
                amount: 26_000,
                category: "大额计划",
                note: "旅行预算",
                date: shifted(days: 75),
                isScheduled: true
            ),
            LedgerTransaction(
                kind: .income,
                amount: 30_000,
                category: "奖金",
                note: "年终奖",
                date: shifted(days: 165),
                isScheduled: true,
                scheduleRecurrence: .yearly
            )
        ].sorted { $0.date > $1.date }

        return FinanceSnapshot(
            monthlyIncome: 25_000,
            monthlyExpense: 12_800,
            annualReturnRate: 0.045,
            savingsBase: 326_500,
            debtBase: 40_000,
            balanceAnchor: date,
            currencyCode: "CNY",
            transactions: transactions
        )
    }
}

struct ProjectionPoint: Identifiable {
    let date: Date
    let balance: Double

    var id: Date { date }
}

struct FinancialPosition: Equatable {
    let savings: Double
    let debt: Double

    var netWorth: Double { savings - debt }
}

enum ProjectionScale {
    static func domain(for values: [Double]) -> ClosedRange<Double> {
        let finiteValues = values.filter(\.isFinite)
        let lower = finiteValues.min() ?? 0
        let upper = finiteValues.max() ?? 1
        let rawSpan = upper - lower
        let span = max(rawSpan, 1)
        let expansion = max(span - rawSpan, 0) / 2
        return (lower - expansion - span * 0.16)...(upper + expansion + span * 0.30)
    }
}

struct ScheduledOccurrence: Identifiable {
    let transaction: LedgerTransaction
    let date: Date

    var id: String { "\(transaction.id.uuidString)-\(date.timeIntervalSinceReferenceDate)" }
    var signedAmount: Double { transaction.signedAmount }
}

struct MonthlyLedgerSummary {
    var income: Double = 0
    var expense: Double = 0

    var net: Double { income - expense }
}

enum LedgerRecurrence: String, CaseIterable {
    case daily
    case weekly
    case biweekly
    case monthly
    case quarterly
    case yearly

    var title: String {
        switch self {
        case .daily: "每天"
        case .weekly: "每周"
        case .biweekly: "每两周"
        case .monthly: "每月"
        case .quarterly: "每季度"
        case .yearly: "每年"
        }
    }

    fileprivate var expectedDays: Double {
        switch self {
        case .daily: 1
        case .weekly: 7
        case .biweekly: 14
        case .monthly: 30.4375
        case .quarterly: 91.3125
        case .yearly: 365.2425
        }
    }

    fileprivate var toleranceDays: Double {
        switch self {
        case .daily: 0.45
        case .weekly: 2
        case .biweekly: 3
        case .monthly: 8
        case .quarterly: 20
        case .yearly: 45
        }
    }

    fileprivate func date(after date: Date, calendar: Calendar) -> Date? {
        switch self {
        case .daily: calendar.date(byAdding: .day, value: 1, to: date)
        case .weekly: calendar.date(byAdding: .day, value: 7, to: date)
        case .biweekly: calendar.date(byAdding: .day, value: 14, to: date)
        case .monthly: calendar.date(byAdding: .month, value: 1, to: date)
        case .quarterly: calendar.date(byAdding: .month, value: 3, to: date)
        case .yearly: calendar.date(byAdding: .year, value: 1, to: date)
        }
    }
}

struct LedgerPattern: Identifiable {
    let id: String
    let kind: TransactionKind
    let category: String
    let note: String
    let amount: Double
    let recurrence: LedgerRecurrence
    let lastDate: Date
    let sampleCount: Int
}

enum FinancialEngine {
    private static let secondsPerYear = 365.2425 * 24 * 60 * 60

    private struct ForecastEvent {
        let date: Date
        let signedAmount: Double
    }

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

    static func position(
        for snapshot: FinanceSnapshot,
        at date: Date,
        calendar: Calendar = .autoupdatingCurrent
    ) -> FinancialPosition {
        let scheduledEffect = snapshot.transactions
            .filter(\.isScheduled)
            .flatMap {
                scheduledOccurrences(
                    for: $0,
                    after: snapshot.balanceAnchor,
                    through: date,
                    calendar: calendar
                )
            }
            .reduce(0) { $0 + $1.signedAmount }

        let cashPosition = snapshot.savingsBase + recurringAccrual(
            from: snapshot.balanceAnchor,
            to: date,
            monthlyIncome: snapshot.monthlyIncome,
            monthlyExpense: snapshot.monthlyExpense,
            calendar: calendar
        ) + scheduledEffect
        return FinancialPosition(
            savings: max(cashPosition, 0),
            debt: snapshot.debtBase + max(-cashPosition, 0)
        )
    }

    static func balance(
        for snapshot: FinanceSnapshot,
        at date: Date,
        calendar: Calendar = .autoupdatingCurrent
    ) -> Double {
        position(for: snapshot, at: date, calendar: calendar).netWorth
    }

    static func secondsInMonth(containing date: Date, calendar: Calendar = .autoupdatingCurrent) -> Double {
        calendar.dateInterval(of: .month, for: date)?.duration ?? 1
    }

    static func scheduleTitle(
        for transaction: LedgerTransaction,
        calendar: Calendar = .autoupdatingCurrent
    ) -> String {
        guard transaction.isScheduled else { return "实时入账" }
        switch transaction.scheduleRecurrence {
        case .once:
            return "单次预约"
        case .daily:
            return "每天"
        case .weekly:
            let weekdays = normalizedWeekdays(for: transaction, calendar: calendar)
            let names = weekdays.map { weekdayTitle($0) }.joined(separator: "、")
            return names.isEmpty ? "每周" : "每周\(names)"
        case .monthly:
            return "每月 \(calendar.component(.day, from: transaction.date)) 日"
        case .yearly:
            let components = calendar.dateComponents([.month, .day], from: transaction.date)
            return "每年 \(components.month ?? 1) 月 \(components.day ?? 1) 日"
        }
    }

    static func scheduledOccurrences(
        for snapshot: FinanceSnapshot,
        after startDate: Date,
        through endDate: Date,
        calendar: Calendar = .autoupdatingCurrent
    ) -> [ScheduledOccurrence] {
        snapshot.transactions
            .filter(\.isScheduled)
            .flatMap {
                scheduledOccurrences(
                    for: $0,
                    after: startDate,
                    through: endDate,
                    calendar: calendar
                )
            }
            .sorted { $0.date < $1.date }
    }

    static func scheduledOccurrences(
        for transaction: LedgerTransaction,
        after startDate: Date,
        through endDate: Date,
        calendar: Calendar = .autoupdatingCurrent
    ) -> [ScheduledOccurrence] {
        guard transaction.isScheduled, endDate > startDate else { return [] }

        switch transaction.scheduleRecurrence {
        case .once:
            guard transaction.date > startDate, transaction.date <= endDate else { return [] }
            return [ScheduledOccurrence(transaction: transaction, date: transaction.date)]
        case .daily, .weekly:
            let weekdays = normalizedWeekdays(for: transaction, calendar: calendar)
            let time = calendar.dateComponents([.hour, .minute, .second, .nanosecond], from: transaction.date)
            var day = calendar.startOfDay(for: max(transaction.date, startDate))
            let lastDay = calendar.startOfDay(for: endDate)
            var occurrences = [ScheduledOccurrence]()

            while day <= lastDay {
                var components = calendar.dateComponents([.year, .month, .day], from: day)
                components.hour = time.hour
                components.minute = time.minute
                components.second = time.second
                components.nanosecond = time.nanosecond
                if let candidate = calendar.date(from: components),
                   candidate >= transaction.date,
                   candidate > startDate,
                   candidate <= endDate,
                   transaction.scheduleRecurrence == .daily
                    || weekdays.contains(calendar.component(.weekday, from: candidate)) {
                    occurrences.append(ScheduledOccurrence(transaction: transaction, date: candidate))
                }
                guard let nextDay = calendar.date(byAdding: .day, value: 1, to: day), nextDay > day else { break }
                day = nextDay
            }
            return occurrences
        case .monthly, .yearly:
            let monthStep = transaction.scheduleRecurrence == .monthly ? 1 : 12
            var monthOffset = 0
            var occurrence = transaction.date
            while occurrence <= startDate {
                monthOffset += monthStep
                guard let next = addingMonthsClamped(
                    monthOffset,
                    to: transaction.date,
                    calendar: calendar
                ), next > occurrence else { return [] }
                occurrence = next
            }
            var occurrences = [ScheduledOccurrence]()
            while occurrence <= endDate {
                occurrences.append(ScheduledOccurrence(transaction: transaction, date: occurrence))
                monthOffset += monthStep
                guard let next = addingMonthsClamped(
                    monthOffset,
                    to: transaction.date,
                    calendar: calendar
                ), next > occurrence else { break }
                occurrence = next
            }
            return occurrences
        }
    }

    static func nextScheduledOccurrence(
        for transaction: LedgerTransaction,
        after date: Date,
        calendar: Calendar = .autoupdatingCurrent
    ) -> ScheduledOccurrence? {
        guard transaction.isScheduled else { return nil }
        if transaction.scheduleRecurrence == .once {
            guard transaction.date > date else { return nil }
            return ScheduledOccurrence(transaction: transaction, date: transaction.date)
        }
        let horizon = calendar.date(byAdding: .year, value: 2, to: date) ?? date.addingTimeInterval(63_115_200)
        return scheduledOccurrences(
            for: transaction,
            after: date,
            through: horizon,
            calendar: calendar
        ).first
    }

    static func recurringLedgerPatterns(
        for snapshot: FinanceSnapshot,
        at date: Date,
        calendar: Calendar = .autoupdatingCurrent
    ) -> [LedgerPattern] {
        let lookbackStart = calendar.date(byAdding: .year, value: -3, to: date) ?? .distantPast
        let historical = snapshot.transactions.filter {
            !$0.isScheduled && $0.date >= lookbackStart && $0.date <= date
        }
        let groups = Dictionary(grouping: historical) { transaction in
            let normalizedNote = transaction.note
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .lowercased()
            let detail = normalizedNote.isEmpty
                ? String(format: "%.2f", transaction.amount)
                : normalizedNote
            return "\(transaction.kind.rawValue)|\(transaction.category.lowercased())|\(detail)"
        }

        return groups.compactMap { signature, transactions in
            let sorted = transactions.sorted { $0.date < $1.date }
            guard sorted.count >= 2 else { return nil }

            let intervals = zip(sorted, sorted.dropFirst()).map {
                $1.date.timeIntervalSince($0.date) / 86_400
            }
            guard let medianInterval = median(intervals), medianInterval > 0 else { return nil }
            guard let recurrence = LedgerRecurrence.allCases.min(by: {
                abs($0.expectedDays - medianInterval) < abs($1.expectedDays - medianInterval)
            }), abs(recurrence.expectedDays - medianInterval) <= recurrence.toleranceDays
            else { return nil }

            let matchingIntervals = intervals.filter {
                abs($0 - recurrence.expectedDays) <= recurrence.toleranceDays
            }.count
            let requiredMatches = max(1, Int(ceil(Double(intervals.count) * 0.60)))
            guard matchingIntervals >= requiredMatches, let latest = sorted.last else { return nil }

            let recentAmounts = sorted.suffix(6).map(\.amount)
            guard let predictedAmount = median(recentAmounts) else { return nil }
            return LedgerPattern(
                id: signature,
                kind: latest.kind,
                category: latest.category,
                note: latest.note,
                amount: predictedAmount,
                recurrence: recurrence,
                lastDate: latest.date,
                sampleCount: sorted.count
            )
        }
        .sorted { $0.lastDate > $1.lastDate }
    }

    static func projectedBalance(
        for snapshot: FinanceSnapshot,
        from forecastDate: Date,
        to targetDate: Date,
        calendar: Calendar = .autoupdatingCurrent
    ) -> Double {
        guard targetDate > forecastDate else {
            return balance(for: snapshot, at: forecastDate, calendar: calendar)
        }

        let patterns = recurringLedgerPatterns(for: snapshot, at: forecastDate, calendar: calendar)
        return projectedBalance(
            for: snapshot,
            from: forecastDate,
            to: targetDate,
            patterns: patterns,
            calendar: calendar
        )
    }

    static func projectedChange(
        for snapshot: FinanceSnapshot,
        from forecastDate: Date,
        overDays days: Int,
        calendar: Calendar = .autoupdatingCurrent
    ) -> Double {
        guard days > 0,
              let targetDate = calendar.date(byAdding: .day, value: days, to: forecastDate)
        else { return 0 }

        return projectedBalance(
            for: snapshot,
            from: forecastDate,
            to: targetDate,
            calendar: calendar
        ) - balance(for: snapshot, at: forecastDate, calendar: calendar)
    }

    private static func projectedBalance(
        for snapshot: FinanceSnapshot,
        from forecastDate: Date,
        to targetDate: Date,
        patterns: [LedgerPattern],
        calendar: Calendar
    ) -> Double {
        var projected = balance(for: snapshot, at: forecastDate, calendar: calendar)
        guard targetDate > forecastDate else { return projected }

        let monthlyNet = snapshot.monthlyIncome - snapshot.monthlyExpense
        let annualRate = min(max(snapshot.annualReturnRate, -0.99), 10)
        let events = forecastEvents(
            for: snapshot,
            patterns: patterns,
            from: forecastDate,
            to: targetDate,
            calendar: calendar
        )
        var eventIndex = 0
        var cursor = forecastDate

        while cursor < targetDate {
            guard let month = calendar.dateInterval(of: .month, for: cursor) else { break }
            let nextEventDate = events.indices.contains(eventIndex)
                ? events[eventIndex].date
                : targetDate
            let segmentEnd = min(targetDate, month.end, nextEventDate)
            let duration = segmentEnd.timeIntervalSince(cursor)
            let cashFlow = monthlyNet * (duration / month.duration)
            let returnFactor = pow(1 + annualRate, duration / secondsPerYear) - 1
            let investableBalance = max(projected + snapshot.debtBase + cashFlow * 0.5, 0)
            projected += cashFlow + investableBalance * returnFactor
            cursor = segmentEnd

            while events.indices.contains(eventIndex), events[eventIndex].date <= cursor {
                projected += events[eventIndex].signedAmount
                eventIndex += 1
            }
        }

        return projected
    }

    static func projectionPoints(
        for snapshot: FinanceSnapshot,
        at date: Date,
        range: DateInterval,
        pointCount: Int,
        calendar: Calendar = .autoupdatingCurrent
    ) -> [ProjectionPoint] {
        let start = max(range.start, date)
        let end = max(range.end, start.addingTimeInterval(1))
        let count = max(pointCount, 2)
        let duration = end.timeIntervalSince(start)
        let patterns = recurringLedgerPatterns(for: snapshot, at: date, calendar: calendar)

        var dates = (0..<count).map { index in
            let ratio = Double(index) / Double(count - 1)
            return start.addingTimeInterval(duration * ratio)
        }
        for transaction in snapshot.transactions where transaction.isScheduled {
            let occurrences = scheduledOccurrences(
                for: transaction,
                after: start,
                through: end,
                calendar: calendar
            )
            guard transaction.scheduleRecurrence == .once || occurrences.count <= 120 else { continue }
            for occurrence in occurrences {
                dates.append(max(start, occurrence.date.addingTimeInterval(-1)))
                dates.append(occurrence.date)
            }
        }

        return Set(dates).sorted().map { pointDate in
            return ProjectionPoint(
                date: pointDate,
                balance: projectedBalance(
                    for: snapshot,
                    from: date,
                    to: pointDate,
                    patterns: patterns,
                    calendar: calendar
                )
            )
        }
    }

    static func projections(
        for snapshot: FinanceSnapshot,
        at date: Date,
        months: Int = 6,
        calendar: Calendar = .autoupdatingCurrent
    ) -> [ProjectionPoint] {
        let patterns = recurringLedgerPatterns(for: snapshot, at: date, calendar: calendar)
        return (0...months).compactMap { offset in
            guard let futureDate = calendar.date(byAdding: .month, value: offset, to: date) else { return nil }
            return ProjectionPoint(
                date: futureDate,
                balance: projectedBalance(
                    for: snapshot,
                    from: date,
                    to: futureDate,
                    patterns: patterns,
                    calendar: calendar
                )
            )
        }
    }

    private static func forecastEvents(
        for snapshot: FinanceSnapshot,
        patterns: [LedgerPattern],
        from startDate: Date,
        to endDate: Date,
        calendar: Calendar
    ) -> [ForecastEvent] {
        var events = scheduledOccurrences(
            for: snapshot,
            after: startDate,
            through: endDate,
            calendar: calendar
        ).map { ForecastEvent(date: $0.date, signedAmount: $0.signedAmount) }

        for pattern in patterns {
            guard var occurrence = pattern.recurrence.date(after: pattern.lastDate, calendar: calendar) else {
                continue
            }
            while occurrence <= startDate {
                guard let next = pattern.recurrence.date(after: occurrence, calendar: calendar), next > occurrence else {
                    break
                }
                occurrence = next
            }
            while occurrence <= endDate {
                let amount = pattern.kind == .income ? pattern.amount : -pattern.amount
                events.append(ForecastEvent(date: occurrence, signedAmount: amount))
                guard let next = pattern.recurrence.date(after: occurrence, calendar: calendar), next > occurrence else {
                    break
                }
                occurrence = next
            }
        }

        return events.sorted { $0.date < $1.date }
    }

    private static func median(_ values: [Double]) -> Double? {
        guard !values.isEmpty else { return nil }
        let sorted = values.sorted()
        let middle = sorted.count / 2
        if sorted.count.isMultiple(of: 2) {
            return (sorted[middle - 1] + sorted[middle]) / 2
        }
        return sorted[middle]
    }

    private static func normalizedWeekdays(
        for transaction: LedgerTransaction,
        calendar: Calendar
    ) -> [Int] {
        if transaction.scheduleWeekdays.isEmpty {
            return [calendar.component(.weekday, from: transaction.date)]
        }
        return Array(Set(transaction.scheduleWeekdays.filter { (1...7).contains($0) })).sorted()
    }

    private static func weekdayTitle(_ weekday: Int) -> String {
        switch weekday {
        case 1: "日"
        case 2: "一"
        case 3: "二"
        case 4: "三"
        case 5: "四"
        case 6: "五"
        case 7: "六"
        default: ""
        }
    }

    private static func addingMonthsClamped(
        _ months: Int,
        to date: Date,
        calendar: Calendar
    ) -> Date? {
        let original = calendar.dateComponents(
            [.year, .month, .day, .hour, .minute, .second, .nanosecond],
            from: date
        )
        guard let year = original.year, let month = original.month else { return nil }
        var startComponents = DateComponents()
        startComponents.calendar = calendar
        startComponents.timeZone = calendar.timeZone
        startComponents.year = year
        startComponents.month = month
        startComponents.day = 1
        guard let monthStart = calendar.date(from: startComponents),
              let targetMonth = calendar.date(byAdding: .month, value: months, to: monthStart),
              let validDays = calendar.range(of: .day, in: .month, for: targetMonth)
        else { return nil }

        var target = calendar.dateComponents([.year, .month], from: targetMonth)
        target.calendar = calendar
        target.timeZone = calendar.timeZone
        target.day = min(original.day ?? 1, validDays.count)
        target.hour = original.hour
        target.minute = original.minute
        target.second = original.second
        target.nanosecond = original.nanosecond
        return calendar.date(from: target)
    }

}
