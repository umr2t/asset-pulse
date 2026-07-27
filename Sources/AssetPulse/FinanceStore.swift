import Combine
import Foundation
import WidgetKit

@MainActor
final class FinanceStore: ObservableObject {
    @Published private(set) var snapshot: FinanceSnapshot
    @Published private(set) var persistenceError: String?
    @Published private(set) var isTutorialActive = false

    private let fileURL: URL
    private var userSnapshot: FinanceSnapshot
    private static let widgetKind = "com.local.assetpulse.net-worth"
    private static let appGroupIdentifier = "group.com.local.assetpulse"

    init(fileURL: URL = FinanceStore.defaultFileURL()) {
        self.fileURL = fileURL
        let initialSnapshot: FinanceSnapshot
        var initialError: String?
        do {
            initialSnapshot = try FinanceStore.load(from: fileURL)
        } catch {
            if let recoveredSnapshot = try? SnapshotBackup.latestValidSnapshot(for: fileURL) {
                initialSnapshot = recoveredSnapshot
                initialError = "主账本无法读取，已从最近的自动备份恢复。"
                if let recoveredData = try? SnapshotBackup.encode(recoveredSnapshot) {
                    try? SnapshotBackup.writeExport(recoveredData, to: fileURL)
                }
            } else {
                initialSnapshot = FinanceSnapshot()
                initialError = "读取本地数据失败：\(error.localizedDescription)"
            }
        }
        self.snapshot = initialSnapshot
        self.userSnapshot = initialSnapshot
        self.persistenceError = initialError

        syncWidgetSnapshot()
    }

    nonisolated static func defaultFileURL() -> URL {
        if let override = ProcessInfo.processInfo.environment["ASSET_PULSE_DATA_FILE"], !override.isEmpty {
            return URL(fileURLWithPath: override)
        }
        let applicationSupport = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first ?? FileManager.default.homeDirectoryForCurrentUser
        return applicationSupport
            .appendingPathComponent("AssetPulse", isDirectory: true)
            .appendingPathComponent("finance.json")
    }

    func balance(at date: Date = Date()) -> Double {
        position(at: date).netWorth
    }

    func position(at date: Date = Date()) -> FinancialPosition {
        FinancialEngine.position(for: snapshot, at: date)
    }

    func incomePerSecond(at date: Date = Date()) -> Double {
        snapshot.monthlyIncome / FinancialEngine.secondsInMonth(containing: date)
    }

    func expensePerSecond(at date: Date = Date()) -> Double {
        snapshot.monthlyExpense / FinancialEngine.secondsInMonth(containing: date)
    }

    func updateConfiguration(
        monthlyIncome: Double,
        monthlyExpense: Double,
        annualReturnRate: Double,
        currentSavings: Double,
        currentDebt: Double,
        currencyCode: String,
        at date: Date = Date()
    ) {
        guard !isTutorialActive else { return }
        snapshot.monthlyIncome = max(monthlyIncome, 0)
        snapshot.monthlyExpense = max(monthlyExpense, 0)
        snapshot.annualReturnRate = min(max(annualReturnRate, -0.99), 10)
        snapshot.version = 5
        snapshot.savingsBase = max(currentSavings, 0)
        snapshot.debtBase = max(currentDebt, 0)
        snapshot.balanceAnchor = date
        snapshot.currencyCode = currencyCode
        persist()
    }

    func addTransaction(
        kind: TransactionKind,
        amount: Double,
        category: String,
        note: String,
        recordedAt date: Date = Date()
    ) {
        guard !isTutorialActive, amount > 0 else { return }
        settle(at: date)

        let transaction = LedgerTransaction(
            kind: kind,
            amount: amount,
            category: category,
            note: note.trimmingCharacters(in: .whitespacesAndNewlines),
            date: date
        )
        snapshot.savingsBase += transaction.signedAmount
        snapshot.transactions.append(transaction)
        snapshot.transactions.sort { $0.date > $1.date }
        persist()
    }

    func addScheduledTransaction(
        kind: TransactionKind,
        amount: Double,
        category: String,
        note: String,
        startDate: Date,
        recurrence: ScheduleRecurrence,
        weekdays: [Int],
        recordedAt date: Date = Date()
    ) {
        guard !isTutorialActive, amount > 0, startDate > date else { return }
        settle(at: date)
        snapshot.transactions.append(
            LedgerTransaction(
                kind: kind,
                amount: amount,
                category: category,
                note: note.trimmingCharacters(in: .whitespacesAndNewlines),
                date: startDate,
                isScheduled: true,
                scheduleRecurrence: recurrence,
                scheduleWeekdays: recurrence == .weekly ? weekdays : []
            )
        )
        snapshot.transactions.sort { $0.date > $1.date }
        persist()
    }

    @discardableResult
    func updateRecordedTransaction(
        id: UUID,
        kind: TransactionKind,
        amount: Double,
        category: String,
        note: String,
        at date: Date = Date()
    ) -> Bool {
        guard !isTutorialActive,
              amount.isFinite,
              amount > 0,
              let index = snapshot.transactions.firstIndex(where: { $0.id == id }) else {
            return false
        }
        let original = snapshot.transactions[index]
        let isRecorded = !original.isScheduled
            || (original.scheduleRecurrence == .once && original.date <= date)
        guard isRecorded else { return false }

        settle(at: date)
        let replacement = LedgerTransaction(
            id: original.id,
            kind: kind,
            amount: amount,
            category: category,
            note: note.trimmingCharacters(in: .whitespacesAndNewlines),
            date: original.date,
            isScheduled: original.isScheduled,
            scheduleRecurrence: original.scheduleRecurrence,
            scheduleWeekdays: original.scheduleWeekdays
        )
        snapshot.savingsBase += replacement.signedAmount - original.signedAmount
        snapshot.transactions[index] = replacement
        snapshot.transactions.sort { $0.date > $1.date }
        persist()
        return true
    }

    @discardableResult
    func updateScheduledTransaction(
        id: UUID,
        kind: TransactionKind,
        amount: Double,
        category: String,
        note: String,
        startDate: Date,
        recurrence: ScheduleRecurrence,
        weekdays: [Int],
        at date: Date = Date()
    ) -> Bool {
        guard !isTutorialActive,
              amount.isFinite,
              amount > 0,
              startDate > date,
              recurrence != .weekly || weekdays.contains(where: { (1...7).contains($0) }),
              let index = snapshot.transactions.firstIndex(where: { $0.id == id }) else {
            return false
        }
        let original = snapshot.transactions[index]
        let isActiveSchedule = original.isScheduled
            && (original.scheduleRecurrence != .once || original.date > date)
        guard isActiveSchedule else { return false }

        settle(at: date)
        snapshot.transactions[index] = LedgerTransaction(
            id: original.id,
            kind: kind,
            amount: amount,
            category: category,
            note: note.trimmingCharacters(in: .whitespacesAndNewlines),
            date: startDate,
            isScheduled: true,
            scheduleRecurrence: recurrence,
            scheduleWeekdays: recurrence == .weekly ? weekdays : []
        )
        snapshot.transactions.sort { $0.date > $1.date }
        persist()
        return true
    }

    func deleteTransactions(ids: Set<UUID>, at date: Date = Date()) {
        guard !isTutorialActive, !ids.isEmpty else { return }
        let removedEffect = snapshot.transactions
            .filter { ids.contains($0.id) }
            .reduce(0) { total, transaction in
                if transaction.isScheduled {
                    if transaction.scheduleRecurrence == .once {
                        return total + (transaction.date <= date ? transaction.signedAmount : 0)
                    }
                    return total + FinancialEngine.scheduledOccurrences(
                        for: transaction,
                        after: snapshot.balanceAnchor,
                        through: date
                    ).reduce(0) { $0 + $1.signedAmount }
                }
                return total + transaction.signedAmount
            }
        settle(at: date)
        snapshot.savingsBase -= removedEffect
        snapshot.transactions.removeAll { ids.contains($0.id) }
        persist()
    }

    func ledgerSummary(containing date: Date, calendar: Calendar = .autoupdatingCurrent) -> MonthlyLedgerSummary {
        guard let month = calendar.dateInterval(of: .month, for: date) else { return MonthlyLedgerSummary() }

        var summary = snapshot.transactions.reduce(into: MonthlyLedgerSummary()) { summary, transaction in
            guard !transaction.isScheduled, month.contains(transaction.date) else { return }
            if transaction.kind == .income {
                summary.income += transaction.amount
            } else {
                summary.expense += transaction.amount
            }
        }
        let dueEnd = min(date, month.end)
        let occurrences = FinancialEngine.scheduledOccurrences(
            for: snapshot,
            after: month.start.addingTimeInterval(-0.001),
            through: dueEnd,
            calendar: calendar
        )
        for occurrence in occurrences {
            if occurrence.transaction.kind == .income {
                summary.income += occurrence.transaction.amount
            } else {
                summary.expense += occurrence.transaction.amount
            }
        }
        return summary
    }

    func dismissPersistenceError() {
        persistenceError = nil
    }

    func exportBackup(to fileURL: URL) throws {
        guard !isTutorialActive else { return }
        try SnapshotBackup.writeExport(SnapshotBackup.encode(snapshot), to: fileURL)
    }

    func restoreBackup(from fileURL: URL) throws {
        guard !isTutorialActive else { return }
        let restoredSnapshot = try SnapshotBackup.decode(Data(contentsOf: fileURL))
        let previousSnapshot = snapshot
        snapshot = restoredSnapshot

        do {
            try saveCurrentSnapshot()
            persistenceError = nil
        } catch {
            snapshot = previousSnapshot
            throw error
        }
    }

    func beginTutorial(at date: Date = Date()) {
        guard !isTutorialActive else { return }
        userSnapshot = snapshot
        snapshot = .tutorialSample(at: date)
        isTutorialActive = true
    }

    func endTutorial() {
        guard isTutorialActive else { return }
        snapshot = userSnapshot
        isTutorialActive = false
        syncWidgetSnapshot()
    }

    private func settle(at date: Date) {
        let currentPosition = position(at: date)
        snapshot.savingsBase = currentPosition.netWorth + snapshot.debtBase
        snapshot.balanceAnchor = date
    }

    private func persist() {
        guard !isTutorialActive else { return }
        do {
            try saveCurrentSnapshot()
            persistenceError = nil
        } catch {
            persistenceError = "保存本地数据失败：\(error.localizedDescription)"
        }
    }

    private func saveCurrentSnapshot() throws {
        try SnapshotBackup.replaceCurrentSnapshot(
            at: fileURL,
            with: SnapshotBackup.encode(snapshot)
        )
        userSnapshot = snapshot
        syncWidgetSnapshot()
    }

    private func syncWidgetSnapshot() {
        guard ProcessInfo.processInfo.environment["ASSET_PULSE_DATA_FILE"] == nil else { return }

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let widgetSnapshot = isTutorialActive ? userSnapshot : snapshot
        guard let data = try? encoder.encode(widgetSnapshot) else { return }

        let localURL = fileURL.deletingLastPathComponent().appendingPathComponent("widget-finance.json")
        try? data.write(to: localURL, options: .atomic)

        if let groupURL = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: Self.appGroupIdentifier
        ) {
            try? FileManager.default.createDirectory(at: groupURL, withIntermediateDirectories: true)
            try? data.write(
                to: groupURL.appendingPathComponent("widget-finance.json"),
                options: .atomic
            )
        }
        WidgetCenter.shared.reloadTimelines(ofKind: Self.widgetKind)
    }

    private static func load(from fileURL: URL) throws -> FinanceSnapshot {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return FinanceSnapshot()
        }
        return try SnapshotBackup.decode(Data(contentsOf: fileURL))
    }
}
