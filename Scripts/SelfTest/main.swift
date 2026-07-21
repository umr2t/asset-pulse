import Foundation

private func require(_ condition: @autoclosure () -> Bool, _ message: String) {
    guard condition() else {
        fatalError("SELF-TEST FAILED: \(message)")
    }
}

private var calendar = Calendar(identifier: .gregorian)
calendar.timeZone = TimeZone(secondsFromGMT: 0)!

let januaryStart = calendar.date(from: DateComponents(year: 2026, month: 1, day: 1))!
let februaryStart = calendar.date(from: DateComponents(year: 2026, month: 2, day: 1))!
let fullMonthAccrual = FinancialEngine.recurringAccrual(
    from: januaryStart,
    to: februaryStart,
    monthlyIncome: 20_000,
    monthlyExpense: 8_000,
    calendar: calendar
)
require(abs(fullMonthAccrual - 12_000) < 0.0001, "full-month accrual")

let partialStart = calendar.date(from: DateComponents(year: 2026, month: 1, day: 16, hour: 12))!
let partialEnd = calendar.date(from: DateComponents(year: 2026, month: 2, day: 15))!
let january = calendar.dateInterval(of: .month, for: partialStart)!
let february = calendar.dateInterval(of: .month, for: partialEnd)!
let expectedPartial = 3_100 * (
    january.end.timeIntervalSince(partialStart) / january.duration
        + partialEnd.timeIntervalSince(february.start) / february.duration
)
let partialAccrual = FinancialEngine.recurringAccrual(
    from: partialStart,
    to: partialEnd,
    monthlyIncome: 3_100,
    monthlyExpense: 0,
    calendar: calendar
)
require(abs(partialAccrual - expectedPartial) < 0.0001, "cross-month accrual")

let transaction = LedgerTransaction(
    kind: .expense,
    amount: 125.5,
    category: "购物",
    note: "键盘",
    date: januaryStart
)
var snapshot = FinanceSnapshot(
    monthlyIncome: 0,
    monthlyExpense: 0,
    balanceBase: 1_000,
    balanceAnchor: januaryStart,
    transactions: [transaction]
)
snapshot.balanceBase += transaction.signedAmount

let encoder = JSONEncoder()
encoder.dateEncodingStrategy = .iso8601
let data = try encoder.encode(snapshot)
let decoder = JSONDecoder()
decoder.dateDecodingStrategy = .iso8601
let restored = try decoder.decode(FinanceSnapshot.self, from: data)
require(abs(FinancialEngine.balance(for: restored, at: januaryStart, calendar: calendar) - 874.5) < 0.0001, "transaction balance")
require(restored.transactions.first?.note == "键盘", "ledger persistence")

let projectionSnapshot = FinanceSnapshot(
    monthlyIncome: 20_000,
    monthlyExpense: 8_000,
    balanceBase: 100_000,
    balanceAnchor: januaryStart
)
let longRangeProjection = FinancialEngine.projections(
    for: projectionSnapshot,
    at: januaryStart,
    months: 360,
    calendar: calendar
)
require(longRangeProjection.count == 361, "360-month projection")
require((longRangeProjection.last?.balance ?? 0) > longRangeProjection[0].balance, "projection trend")

print("AssetPulse self-test passed: accrual, persistence, and long-range projection")
