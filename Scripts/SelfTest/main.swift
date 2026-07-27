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
    savingsBase: 1_000,
    balanceAnchor: januaryStart,
    transactions: [transaction]
)
snapshot.savingsBase += transaction.signedAmount

let encoder = JSONEncoder()
encoder.dateEncodingStrategy = .iso8601
let data = try encoder.encode(snapshot)
let decoder = JSONDecoder()
decoder.dateDecodingStrategy = .iso8601
let restored = try decoder.decode(FinanceSnapshot.self, from: data)
require(abs(FinancialEngine.balance(for: restored, at: januaryStart, calendar: calendar) - 874.5) < 0.0001, "transaction balance")
require(restored.transactions.first?.note == "键盘", "ledger persistence")
require(restored.transactions.first?.isScheduled == false, "transaction scheduling persistence")

let legacyJSON = """
{
  "version": 1,
  "monthlyIncome": 10000,
  "monthlyExpense": 5000,
  "balanceBase": 20000,
  "balanceAnchor": "2026-01-01T00:00:00Z",
  "currencyCode": "CNY",
  "transactions": []
}
""".data(using: .utf8)!
let migrated = try decoder.decode(FinanceSnapshot.self, from: legacyJSON)
require(migrated.version == 5, "snapshot migration version")
require(migrated.annualReturnRate == 0, "legacy annual return default")
require(migrated.savingsBase == 20_000 && migrated.debtBase == 0, "positive legacy balance migrates to savings")

let legacyDebtJSON = """
{
  "version": 4,
  "monthlyIncome": 0,
  "monthlyExpense": 0,
  "balanceBase": -8000,
  "balanceAnchor": "2026-01-01T00:00:00Z",
  "currencyCode": "CNY",
  "transactions": []
}
""".data(using: .utf8)!
let migratedDebt = try decoder.decode(FinanceSnapshot.self, from: legacyDebtJSON)
require(migratedDebt.savingsBase == 0 && migratedDebt.debtBase == 8_000, "negative legacy balance migrates to debt")

let projectionSnapshot = FinanceSnapshot(
    monthlyIncome: 20_000,
    monthlyExpense: 8_000,
    savingsBase: 100_000,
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

let rollingStart = calendar.date(from: DateComponents(year: 2026, month: 1, day: 30, hour: 12))!
let rollingSnapshot = FinanceSnapshot(
    monthlyIncome: 31_000,
    monthlyExpense: 0,
    savingsBase: 100_000,
    balanceAnchor: rollingStart
)
let rollingChange = FinancialEngine.projectedChange(
    for: rollingSnapshot,
    from: rollingStart,
    overDays: 30,
    calendar: calendar
)
let rollingChangeOneSecondLater = FinancialEngine.projectedChange(
    for: rollingSnapshot,
    from: rollingStart.addingTimeInterval(1),
    overDays: 30,
    calendar: calendar
)
require(abs(rollingChange - 33_000) < 0.0001, "rolling 30-day projected change")
require(abs(rollingChangeOneSecondLater - rollingChange) < 0.0001, "rolling forecast window does not shrink")

let userSnapshotBeforeTutorial = FinanceSnapshot(
    monthlyIncome: 8_000,
    monthlyExpense: 3_000,
    savingsBase: 50_000,
    balanceAnchor: januaryStart
)
var tutorialSnapshot = FinanceSnapshot.tutorialSample(at: januaryStart, calendar: calendar)
require(tutorialSnapshot.monthlyIncome == 25_000, "tutorial sample monthly income")
require(tutorialSnapshot.transactions.contains(where: \.isScheduled), "tutorial sample schedules")
require(
    FinancialEngine.recurringLedgerPatterns(for: tutorialSnapshot, at: januaryStart, calendar: calendar)
        .contains { $0.note == "咖啡" },
    "tutorial sample learned pattern"
)
tutorialSnapshot.savingsBase = 0
require(userSnapshotBeforeTutorial.savingsBase == 50_000, "tutorial sample is independent from user data")

let positionSnapshot = FinanceSnapshot(
    savingsBase: 120_000,
    debtBase: 45_000,
    balanceAnchor: januaryStart
)
let position = FinancialEngine.position(for: positionSnapshot, at: januaryStart, calendar: calendar)
require(position.savings == 120_000 && position.debt == 45_000, "separate savings and debt position")
require(position.netWorth == 75_000, "net worth equals savings minus debt")
let overdraftSnapshot = FinanceSnapshot(
    savingsBase: -100,
    debtBase: 50,
    balanceAnchor: januaryStart
)
let overdraftPosition = FinancialEngine.position(for: overdraftSnapshot, at: januaryStart, calendar: calendar)
require(
    overdraftPosition.savings == 0 && overdraftPosition.debt == 150 && overdraftPosition.netWorth == -150,
    "overdraft is presented as additional debt"
)

let focusedProjectionDomain = ProjectionScale.domain(for: [10_000_000, 10_003_000])
require(focusedProjectionDomain.lowerBound < 10_000_000, "projection domain lower padding")
require(focusedProjectionDomain.upperBound > 10_003_000, "projection domain upper padding")
require(
    focusedProjectionDomain.upperBound - focusedProjectionDomain.lowerBound < 5_000,
    "projection domain follows visible movement instead of absolute balance"
)
let constantProjectionDomain = ProjectionScale.domain(for: [50_000])
require(
    constantProjectionDomain.lowerBound < 50_000 && constantProjectionDomain.upperBound > 50_000,
    "constant projection keeps a valid y domain"
)

let oneYearLater = calendar.date(byAdding: .year, value: 1, to: januaryStart)!
let returnSnapshot = FinanceSnapshot(
    monthlyIncome: 20_000,
    monthlyExpense: 8_000,
    annualReturnRate: 0.12,
    savingsBase: 100_000,
    balanceAnchor: januaryStart
)
let projectedWithReturn = FinancialEngine.projectedBalance(
    for: returnSnapshot,
    from: januaryStart,
    to: oneYearLater,
    calendar: calendar
)
require(projectedWithReturn > 100_000 + (20_000 - 8_000) * 12, "annual return projection")

let savingsReturnSnapshot = FinanceSnapshot(
    annualReturnRate: 0.10,
    savingsBase: 100_000,
    debtBase: 40_000,
    balanceAnchor: januaryStart
)
let projectedSavingsReturn = FinancialEngine.projectedBalance(
    for: savingsReturnSnapshot,
    from: januaryStart,
    to: oneYearLater,
    calendar: calendar
)
require(projectedSavingsReturn > 69_900, "investment return applies to savings rather than net worth")

let coffeeFirst = LedgerTransaction(
    kind: .expense,
    amount: 10,
    category: "餐饮",
    note: "咖啡",
    date: januaryStart
)
let coffeeSecondDate = calendar.date(byAdding: .day, value: 7, to: januaryStart)!
let coffeeSecond = LedgerTransaction(
    kind: .expense,
    amount: 10,
    category: "餐饮",
    note: "咖啡",
    date: coffeeSecondDate
)
let patternForecastStart = calendar.date(byAdding: .day, value: 8, to: januaryStart)!
let patternForecastEnd = calendar.date(byAdding: .day, value: 28, to: januaryStart)!
let patternSnapshot = FinanceSnapshot(
    savingsBase: 100,
    balanceAnchor: patternForecastStart,
    transactions: [coffeeFirst, coffeeSecond]
)
let coffeePatterns = FinancialEngine.recurringLedgerPatterns(
    for: patternSnapshot,
    at: patternForecastStart,
    calendar: calendar
)
require(coffeePatterns.count == 1, "weekly ledger pattern detection")
require(coffeePatterns[0].recurrence == .weekly, "weekly cadence fitting")
require(coffeePatterns[0].amount == 10, "pattern amount fitting")
require(
    FinancialEngine.projectedBalance(
        for: patternSnapshot,
        from: patternForecastStart,
        to: patternForecastEnd,
        calendar: calendar
    ) == 70,
    "weekly ledger pattern forecast"
)

let coffeeThirdDate = calendar.date(byAdding: .day, value: 14, to: januaryStart)!
let fittedSnapshot = FinanceSnapshot(
    savingsBase: 90,
    balanceAnchor: coffeeThirdDate,
    transactions: [
        coffeeFirst,
        coffeeSecond,
        LedgerTransaction(
            kind: .expense,
            amount: 10,
            category: "餐饮",
            note: "咖啡",
            date: coffeeThirdDate
        )
    ]
)
let nextCoffeeDate = calendar.date(byAdding: .day, value: 21, to: januaryStart)!
require(
    FinancialEngine.projectedBalance(
        for: fittedSnapshot,
        from: coffeeThirdDate,
        to: nextCoffeeDate,
        calendar: calendar
    ) == 80,
    "actual entry replaces the fitted occurrence"
)

let scheduledDate = calendar.date(byAdding: .year, value: 1, to: januaryStart)!
let scheduledExpense = LedgerTransaction(
    kind: .expense,
    amount: 1_000_000,
    category: "购房",
    date: scheduledDate,
    isScheduled: true
)
let scheduledSnapshot = FinanceSnapshot(
    savingsBase: 1_200_000,
    balanceAnchor: januaryStart,
    transactions: [scheduledExpense]
)
let beforeScheduledDate = scheduledDate.addingTimeInterval(-1)
require(
    FinancialEngine.balance(for: scheduledSnapshot, at: beforeScheduledDate, calendar: calendar) == 1_200_000,
    "scheduled transaction stays out of current balance"
)
require(
    FinancialEngine.balance(for: scheduledSnapshot, at: scheduledDate, calendar: calendar) == 200_000,
    "scheduled transaction enters balance when due"
)
require(
    FinancialEngine.projectedBalance(
        for: scheduledSnapshot,
        from: januaryStart,
        to: scheduledDate,
        calendar: calendar
    ) == 200_000,
    "scheduled transaction appears in projection"
)

let recurringStart = calendar.date(from: DateComponents(year: 2026, month: 1, day: 2, hour: 9))!
let recurringEnd = calendar.date(from: DateComponents(year: 2026, month: 1, day: 14, hour: 10))!
let dailyIncome = LedgerTransaction(
    kind: .income,
    amount: 5,
    category: "其他收入",
    note: "每日签到",
    date: recurringStart,
    isScheduled: true,
    scheduleRecurrence: .daily
)
let weeklyCoffee = LedgerTransaction(
    kind: .expense,
    amount: 10,
    category: "餐饮",
    note: "工作日咖啡",
    date: recurringStart.addingTimeInterval(3_600),
    isScheduled: true,
    scheduleRecurrence: .weekly,
    scheduleWeekdays: [2, 4]
)
let recurringScheduleSnapshot = FinanceSnapshot(
    savingsBase: 1_000,
    balanceAnchor: januaryStart.addingTimeInterval(9 * 3_600),
    transactions: [dailyIncome, weeklyCoffee]
)
let scheduledOccurrences = FinancialEngine.scheduledOccurrences(
    for: recurringScheduleSnapshot,
    after: recurringScheduleSnapshot.balanceAnchor,
    through: recurringEnd,
    calendar: calendar
)
require(scheduledOccurrences.filter { $0.transaction.note == "每日签到" }.count == 13, "daily schedule")
require(scheduledOccurrences.filter { $0.transaction.note == "工作日咖啡" }.count == 4, "weekday schedule")
require(
    FinancialEngine.balance(for: recurringScheduleSnapshot, at: recurringEnd, calendar: calendar) == 1_025,
    "recurring schedules enter live balance"
)
require(
    FinancialEngine.projectedBalance(
        for: recurringScheduleSnapshot,
        from: recurringScheduleSnapshot.balanceAnchor,
        to: recurringEnd,
        calendar: calendar
    ) == 1_025,
    "recurring schedules enter projection"
)

let monthEndSchedule = LedgerTransaction(
    kind: .income,
    amount: 1,
    category: "其他收入",
    note: "月末",
    date: calendar.date(from: DateComponents(year: 2026, month: 1, day: 31, hour: 9))!,
    isScheduled: true,
    scheduleRecurrence: .monthly
)
let marchEnd = calendar.date(from: DateComponents(year: 2026, month: 3, day: 31, hour: 9))!
let monthEndOccurrences = FinancialEngine.scheduledOccurrences(
    for: monthEndSchedule,
    after: januaryStart,
    through: marchEnd,
    calendar: calendar
)
require(
    monthEndOccurrences.map { calendar.component(.day, from: $0.date) } == [31, 28, 31],
    "month-end schedules stay anchored"
)

let portableBackupJSON = """
{
  "version": 5,
  "monthlyIncome": 10000,
  "monthlyExpense": 4000,
  "annualReturnRate": 0.04,
  "savingsBase": 1000,
  "debtBase": 200,
  "balanceAnchor": "2026-07-27T06:00:00.000Z",
  "currencyCode": "CNY",
  "transactions": []
}
""".data(using: .utf8)!
let portableBackup = try SnapshotBackup.decode(portableBackupJSON)
require(portableBackup.savingsBase == 1_000 && portableBackup.debtBase == 200, "portable backup decode")

let backupRoot = FileManager.default.temporaryDirectory
    .appendingPathComponent("asset-pulse-self-test-\(UUID().uuidString)", isDirectory: true)
let backupTarget = backupRoot.appendingPathComponent("finance.json")
defer { try? FileManager.default.removeItem(at: backupRoot) }
for index in 0...12 {
    let archivedSnapshot = FinanceSnapshot(
        savingsBase: Double(index),
        balanceAnchor: januaryStart
    )
    try SnapshotBackup.replaceCurrentSnapshot(
        at: backupTarget,
        with: SnapshotBackup.encode(archivedSnapshot),
        at: januaryStart.addingTimeInterval(Double(index))
    )
}
let backupDirectory = backupRoot.appendingPathComponent("Backups", isDirectory: true)
let backupFiles = try FileManager.default.contentsOfDirectory(
    at: backupDirectory,
    includingPropertiesForKeys: nil
).sorted { $0.lastPathComponent < $1.lastPathComponent }
let latestBackupURL = try SnapshotBackup.latestAutomaticBackup(for: backupTarget)
require(backupFiles.count == 10, "rolling backup retention")
require(latestBackupURL?.lastPathComponent == backupFiles.last?.lastPathComponent, "latest automatic backup")
let currentBackupSnapshot = try SnapshotBackup.decode(Data(contentsOf: backupTarget))
require(currentBackupSnapshot.savingsBase == 12, "current snapshot after backup")
let archivedSavings = try backupFiles.map {
    try SnapshotBackup.decode(Data(contentsOf: $0)).savingsBase
}
require(archivedSavings == Array(2...11).map { Double($0) }, "latest automatic backups are retained")
try "{broken".data(using: .utf8)!.write(to: latestBackupURL!)
let fallbackBackupSnapshot = try SnapshotBackup.latestValidSnapshot(for: backupTarget)
require(fallbackBackupSnapshot?.savingsBase == 10, "automatic recovery skips a damaged backup")

print("AssetPulse self-test passed: accrual, asset-debt migration, tutorial isolation, chart scaling, rolling forecast, pattern fitting, investment forecast, recurring scheduling, long-range projection, and rolling backups")
