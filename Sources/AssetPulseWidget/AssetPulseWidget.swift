import Foundation
import SwiftUI
import WidgetKit

private let widgetKind = "com.local.assetpulse.net-worth"
private let appGroupIdentifier = "group.com.local.assetpulse"

private enum WidgetTransactionKind: String, Codable {
    case income
    case expense
}

private enum WidgetScheduleRecurrence: String, Codable {
    case once
    case daily
    case weekly
    case monthly
    case yearly
}

private struct WidgetTransaction: Codable {
    let kind: WidgetTransactionKind
    let amount: Double
    let category: String
    let date: Date
    let isScheduled: Bool?
    let scheduleRecurrence: WidgetScheduleRecurrence?
    let scheduleWeekdays: [Int]?

    var signedAmount: Double { kind == .income ? amount : -amount }
}

private struct WidgetFinanceSnapshot: Decodable {
    let monthlyIncome: Double
    let monthlyExpense: Double
    let savingsBase: Double
    let debtBase: Double
    let balanceAnchor: Date
    let currencyCode: String
    let transactions: [WidgetTransaction]

    private enum CodingKeys: String, CodingKey {
        case monthlyIncome
        case monthlyExpense
        case savingsBase
        case debtBase
        case legacyBalanceBase = "balanceBase"
        case balanceAnchor
        case currencyCode
        case transactions
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        monthlyIncome = try container.decode(Double.self, forKey: .monthlyIncome)
        monthlyExpense = try container.decode(Double.self, forKey: .monthlyExpense)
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
        transactions = try container.decodeIfPresent([WidgetTransaction].self, forKey: .transactions) ?? []
    }

    func balance(at date: Date, calendar: Calendar = .autoupdatingCurrent) -> Double {
        let scheduled = transactions
            .filter { $0.isScheduled == true }
            .flatMap { scheduledDates(for: $0, after: balanceAnchor, through: date, calendar: calendar) }
            .reduce(0) { $0 + $1.transaction.signedAmount }
        return savingsBase - debtBase
            + recurringAccrual(from: balanceAnchor, to: date, calendar: calendar)
            + scheduled
    }

    func secondsInMonth(containing date: Date, calendar: Calendar = .autoupdatingCurrent) -> Double {
        calendar.dateInterval(of: .month, for: date)?.duration ?? 1
    }

    func nextScheduled(after date: Date, calendar: Calendar = .autoupdatingCurrent) -> WidgetOccurrence? {
        let horizon = calendar.date(byAdding: .year, value: 2, to: date) ?? date.addingTimeInterval(63_115_200)
        return transactions
            .filter { $0.isScheduled == true }
            .compactMap { transaction -> WidgetOccurrence? in
                if transaction.scheduleRecurrence ?? .once == .once {
                    return transaction.date > date
                        ? WidgetOccurrence(transaction: transaction, date: transaction.date)
                        : nil
                }
                return scheduledDates(
                    for: transaction,
                    after: date,
                    through: horizon,
                    calendar: calendar
                ).first
            }
            .min { $0.date < $1.date }
    }

    private func recurringAccrual(
        from startDate: Date,
        to endDate: Date,
        calendar: Calendar
    ) -> Double {
        guard endDate > startDate else { return 0 }
        let monthlyNet = monthlyIncome - monthlyExpense
        var cursor = startDate
        var total = 0.0

        while cursor < endDate {
            guard let month = calendar.dateInterval(of: .month, for: cursor) else { break }
            let segmentEnd = min(endDate, month.end)
            total += monthlyNet * (segmentEnd.timeIntervalSince(cursor) / month.duration)
            cursor = segmentEnd
        }
        return total
    }

    private func scheduledDates(
        for transaction: WidgetTransaction,
        after startDate: Date,
        through endDate: Date,
        calendar: Calendar
    ) -> [WidgetOccurrence] {
        guard transaction.isScheduled == true, endDate > startDate else { return [] }
        let recurrence = transaction.scheduleRecurrence ?? .once
        if recurrence == .once {
            return transaction.date > startDate && transaction.date <= endDate
                ? [WidgetOccurrence(transaction: transaction, date: transaction.date)]
                : []
        }

        if recurrence == .daily || recurrence == .weekly {
            let weekdays = (transaction.scheduleWeekdays ?? []).filter { (1...7).contains($0) }
            let selectedWeekdays = weekdays.isEmpty
                ? [calendar.component(.weekday, from: transaction.date)]
                : weekdays
            let time = calendar.dateComponents([.hour, .minute, .second, .nanosecond], from: transaction.date)
            var day = calendar.startOfDay(for: max(transaction.date, startDate))
            let lastDay = calendar.startOfDay(for: endDate)
            var result = [WidgetOccurrence]()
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
                   recurrence == .daily || selectedWeekdays.contains(calendar.component(.weekday, from: candidate)) {
                    result.append(WidgetOccurrence(transaction: transaction, date: candidate))
                }
                guard let next = calendar.date(byAdding: .day, value: 1, to: day), next > day else { break }
                day = next
            }
            return result
        }

        let monthStep = recurrence == .monthly ? 1 : 12
        var monthOffset = 0
        var occurrence = transaction.date
        while occurrence <= startDate {
            monthOffset += monthStep
            guard let next = addingMonthsClamped(monthOffset, to: transaction.date, calendar: calendar),
                  next > occurrence else { return [] }
            occurrence = next
        }
        var result = [WidgetOccurrence]()
        while occurrence <= endDate {
            result.append(WidgetOccurrence(transaction: transaction, date: occurrence))
            monthOffset += monthStep
            guard let next = addingMonthsClamped(monthOffset, to: transaction.date, calendar: calendar),
                  next > occurrence else { break }
            occurrence = next
        }
        return result
    }

    private func addingMonthsClamped(_ months: Int, to date: Date, calendar: Calendar) -> Date? {
        let original = calendar.dateComponents(
            [.year, .month, .day, .hour, .minute, .second, .nanosecond],
            from: date
        )
        guard let year = original.year, let month = original.month else { return nil }
        var start = DateComponents()
        start.calendar = calendar
        start.timeZone = calendar.timeZone
        start.year = year
        start.month = month
        start.day = 1
        guard let monthStart = calendar.date(from: start),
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

private struct WidgetOccurrence {
    let transaction: WidgetTransaction
    let date: Date
}

private struct AssetPulseEntry: TimelineEntry {
    let date: Date
    let balance: Double
    let monthlyNet: Double
    let netPerSecond: Double
    let currencyCode: String
    let nextScheduledTitle: String?
    let nextScheduledAmount: Double?
    let nextScheduledDate: Date?
}

private struct AssetPulseProvider: TimelineProvider {
    func placeholder(in context: Context) -> AssetPulseEntry {
        AssetPulseEntry(
            date: Date(),
            balance: 128_650.42,
            monthlyNet: 14_400,
            netPerSecond: 0.005376,
            currencyCode: "CNY",
            nextScheduledTitle: "购房",
            nextScheduledAmount: -1_000_000,
            nextScheduledDate: Calendar.current.date(byAdding: .year, value: 1, to: Date())
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (AssetPulseEntry) -> Void) {
        completion(entry(at: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<AssetPulseEntry>) -> Void) {
        let now = Date()
        let entries = (0...12).compactMap { offset -> AssetPulseEntry? in
            guard let date = Calendar.current.date(byAdding: .minute, value: offset * 5, to: now) else {
                return nil
            }
            return entry(at: date)
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }

    private func entry(at date: Date) -> AssetPulseEntry {
        guard let snapshot = loadSnapshot() else {
            return AssetPulseEntry(
                date: date,
                balance: 0,
                monthlyNet: 0,
                netPerSecond: 0,
                currencyCode: "CNY",
                nextScheduledTitle: nil,
                nextScheduledAmount: nil,
                nextScheduledDate: nil
            )
        }

        let nextScheduled = snapshot.nextScheduled(after: date)
        let monthlyNet = snapshot.monthlyIncome - snapshot.monthlyExpense
        return AssetPulseEntry(
            date: date,
            balance: snapshot.balance(at: date),
            monthlyNet: monthlyNet,
            netPerSecond: monthlyNet / snapshot.secondsInMonth(containing: date),
            currencyCode: snapshot.currencyCode,
            nextScheduledTitle: nextScheduled?.transaction.category,
            nextScheduledAmount: nextScheduled?.transaction.signedAmount,
            nextScheduledDate: nextScheduled?.date
        )
    }

    private func loadSnapshot() -> WidgetFinanceSnapshot? {
        let fileManager = FileManager.default
        var urls = [URL]()
        if let groupURL = fileManager.containerURL(
            forSecurityApplicationGroupIdentifier: appGroupIdentifier
        ) {
            urls.append(groupURL.appendingPathComponent("widget-finance.json"))
        }
        urls.append(
            fileManager.homeDirectoryForCurrentUser
                .appendingPathComponent("Library/Application Support/AssetPulse/widget-finance.json")
        )
        urls.append(
            fileManager.homeDirectoryForCurrentUser
                .appendingPathComponent("Library/Application Support/AssetPulse/finance.json")
        )

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        for url in urls where fileManager.fileExists(atPath: url.path) {
            if let data = try? Data(contentsOf: url),
               let snapshot = try? decoder.decode(WidgetFinanceSnapshot.self, from: data) {
                return snapshot
            }
        }
        return nil
    }
}

private struct AssetPulseWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: AssetPulseEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "waveform.path.ecg")
                    .foregroundStyle(.blue)
                Text("资产脉搏")
                    .font(.caption.weight(.semibold))
                Spacer()
                Text(entry.date, style: .time)
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(entry.balance >= 0 ? "当前净资产" : "当前净负债")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Text(currency(entry.balance, digits: 2))
                    .font(family == .systemSmall ? .title3.weight(.bold) : .title2.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(entry.balance >= 0 ? Color.primary : Color.red)
                    .lineLimit(1)
                    .minimumScaleFactor(0.62)
                    .privacySensitive()
            }

            if family == .systemMedium {
                HStack(spacing: 18) {
                    metric(
                        title: "月度净流入",
                        value: currency(entry.monthlyNet, digits: 0, signed: true),
                        color: entry.monthlyNet >= 0 ? .green : .red
                    )
                    metric(
                        title: "每秒净变化",
                        value: currency(entry.netPerSecond, digits: 6, signed: true),
                        color: entry.netPerSecond >= 0 ? .blue : .red
                    )
                    if let title = entry.nextScheduledTitle,
                       let amount = entry.nextScheduledAmount,
                       let date = entry.nextScheduledDate {
                        metric(
                            title: "\(title) · \(date.formatted(.dateTime.month().day()))",
                            value: currency(amount, digits: 0, signed: true),
                            color: amount >= 0 ? .green : .red
                        )
                    }
                }
            } else {
                Text("每秒 \(currency(entry.netPerSecond, digits: 6, signed: true))")
                    .font(.caption.monospacedDigit().weight(.medium))
                    .foregroundStyle(entry.netPerSecond >= 0 ? Color.blue : Color.red)
            }

            Spacer(minLength: 0)
        }
        .containerBackground(.fill.tertiary, for: .widget)
    }

    private func metric(title: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(value)
                .font(.caption.monospacedDigit().weight(.semibold))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
                .privacySensitive()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func currency(_ value: Double, digits: Int, signed: Bool = false) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = entry.currencyCode
        formatter.minimumFractionDigits = digits
        formatter.maximumFractionDigits = digits
        let formatted = formatter.string(from: NSNumber(value: abs(value))) ?? "\(abs(value))"
        if value < 0 { return "-\(formatted)" }
        return signed && value > 0 ? "+\(formatted)" : formatted
    }
}

@main
struct AssetPulseWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: widgetKind, provider: AssetPulseProvider()) { entry in
            AssetPulseWidgetView(entry: entry)
        }
        .configurationDisplayName("资产脉搏")
        .description("查看当前净资产、现金流速度与下一笔预约收支。")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
