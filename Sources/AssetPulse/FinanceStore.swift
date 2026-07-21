import Combine
import Foundation

@MainActor
final class FinanceStore: ObservableObject {
    @Published private(set) var snapshot: FinanceSnapshot
    @Published private(set) var persistenceError: String?

    private let fileURL: URL

    init(fileURL: URL = FinanceStore.defaultFileURL()) {
        self.fileURL = fileURL

        do {
            self.snapshot = try FinanceStore.load(from: fileURL)
        } catch {
            self.snapshot = FinanceSnapshot()
            self.persistenceError = "读取本地数据失败：\(error.localizedDescription)"
        }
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
        FinancialEngine.balance(for: snapshot, at: date)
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
        currentBalance: Double,
        currencyCode: String,
        at date: Date = Date()
    ) {
        snapshot.monthlyIncome = max(monthlyIncome, 0)
        snapshot.monthlyExpense = max(monthlyExpense, 0)
        snapshot.balanceBase = currentBalance
        snapshot.balanceAnchor = date
        snapshot.currencyCode = currencyCode
        persist()
    }

    func addTransaction(
        kind: TransactionKind,
        amount: Double,
        category: String,
        note: String,
        date transactionDate: Date,
        recordedAt date: Date = Date()
    ) {
        guard amount > 0 else { return }
        settle(at: date)

        let transaction = LedgerTransaction(
            kind: kind,
            amount: amount,
            category: category,
            note: note.trimmingCharacters(in: .whitespacesAndNewlines),
            date: transactionDate
        )
        snapshot.balanceBase += transaction.signedAmount
        snapshot.transactions.append(transaction)
        snapshot.transactions.sort { $0.date > $1.date }
        persist()
    }

    func deleteTransactions(ids: Set<UUID>, at date: Date = Date()) {
        guard !ids.isEmpty else { return }
        settle(at: date)

        let removedEffect = snapshot.transactions
            .filter { ids.contains($0.id) }
            .reduce(0) { $0 + $1.signedAmount }
        snapshot.balanceBase -= removedEffect
        snapshot.transactions.removeAll { ids.contains($0.id) }
        persist()
    }

    func ledgerSummary(containing date: Date, calendar: Calendar = .autoupdatingCurrent) -> MonthlyLedgerSummary {
        guard let month = calendar.dateInterval(of: .month, for: date) else { return MonthlyLedgerSummary() }

        return snapshot.transactions.reduce(into: MonthlyLedgerSummary()) { summary, transaction in
            guard month.contains(transaction.date) else { return }
            if transaction.kind == .income {
                summary.income += transaction.amount
            } else {
                summary.expense += transaction.amount
            }
        }
    }

    func dismissPersistenceError() {
        persistenceError = nil
    }

    private func settle(at date: Date) {
        snapshot.balanceBase = balance(at: date)
        snapshot.balanceAnchor = date
    }

    private func persist() {
        do {
            try FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(snapshot).write(to: fileURL, options: .atomic)
        } catch {
            persistenceError = "保存本地数据失败：\(error.localizedDescription)"
        }
    }

    private static func load(from fileURL: URL) throws -> FinanceSnapshot {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return FinanceSnapshot()
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(FinanceSnapshot.self, from: Data(contentsOf: fileURL))
    }
}
