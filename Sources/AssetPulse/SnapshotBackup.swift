import Foundation

enum SnapshotBackupError: LocalizedError {
    case tooLarge
    case invalidSnapshot

    var errorDescription: String? {
        switch self {
        case .tooLarge:
            "备份文件超过 5 MB，无法处理"
        case .invalidSnapshot:
            "文件不是有效的资产脉搏备份"
        }
    }
}

enum SnapshotBackup {
    static let maximumByteCount = 5 * 1024 * 1024
    static let retainedBackupCount = 10

    static func encode(_ snapshot: FinanceSnapshot) throws -> Data {
        try validate(snapshot)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(snapshot)
        guard data.count <= maximumByteCount else { throw SnapshotBackupError.tooLarge }
        return data
    }

    static func decode(_ data: Data) throws -> FinanceSnapshot {
        guard data.count <= maximumByteCount else { throw SnapshotBackupError.tooLarge }

        do {
            let snapshot = try makeDecoder().decode(FinanceSnapshot.self, from: data)
            try validate(snapshot)
            return snapshot
        } catch let error as SnapshotBackupError {
            throw error
        } catch {
            throw SnapshotBackupError.invalidSnapshot
        }
    }

    static func replaceCurrentSnapshot(
        at fileURL: URL,
        with data: Data,
        at date: Date = Date(),
        retaining retainedCount: Int = retainedBackupCount
    ) throws {
        guard data.count <= maximumByteCount else { throw SnapshotBackupError.tooLarge }

        let fileManager = FileManager.default
        let directory = fileURL.deletingLastPathComponent()
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)

        if fileManager.fileExists(atPath: fileURL.path) {
            let backupDirectory = directory.appendingPathComponent("Backups", isDirectory: true)
            try fileManager.createDirectory(at: backupDirectory, withIntermediateDirectories: true)
            let backupURL = backupDirectory.appendingPathComponent(
                "finance-\(archiveTimestamp(date))-\(UUID().uuidString.prefix(8)).json"
            )
            try fileManager.copyItem(at: fileURL, to: backupURL)
            try pruneBackups(in: backupDirectory, retaining: retainedCount)
        }

        try data.write(to: fileURL, options: .atomic)
    }

    static func writeExport(_ data: Data, to fileURL: URL) throws {
        guard data.count <= maximumByteCount else { throw SnapshotBackupError.tooLarge }
        try data.write(to: fileURL, options: .atomic)
    }

    static func latestAutomaticBackup(for fileURL: URL) throws -> URL? {
        try automaticBackups(for: fileURL).first
    }

    static func latestValidSnapshot(for fileURL: URL) throws -> FinanceSnapshot? {
        for backupURL in try automaticBackups(for: fileURL) {
            if let snapshot = try? decode(Data(contentsOf: backupURL)) {
                return snapshot
            }
        }
        return nil
    }

    private static func automaticBackups(for fileURL: URL) throws -> [URL] {
        let backupDirectory = fileURL.deletingLastPathComponent()
            .appendingPathComponent("Backups", isDirectory: true)
        guard FileManager.default.fileExists(atPath: backupDirectory.path) else { return [] }

        return try FileManager.default.contentsOfDirectory(
            at: backupDirectory,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        )
        .filter { $0.pathExtension.lowercased() == "json" }
        .sorted { $0.lastPathComponent > $1.lastPathComponent }
    }

    static func defaultFilename(at date: Date = Date()) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd_HHmm"
        return "AssetPulse-Backup-\(formatter.string(from: date)).json"
    }

    private static func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let value = try container.decode(String.self)
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = formatter.date(from: value) {
                return date
            }
            formatter.formatOptions = [.withInternetDateTime]
            if let date = formatter.date(from: value) {
                return date
            }
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Invalid ISO 8601 date"
            )
        }
        return decoder
    }

    private static func validate(_ snapshot: FinanceSnapshot) throws {
        let supportedCurrencies = ["CNY", "USD", "HKD", "EUR", "JPY", "GBP"]
        guard snapshot.monthlyIncome.isFinite,
              snapshot.monthlyIncome >= 0,
              snapshot.monthlyExpense.isFinite,
              snapshot.monthlyExpense >= 0,
              snapshot.annualReturnRate.isFinite,
              (-0.99...10).contains(snapshot.annualReturnRate),
              snapshot.savingsBase.isFinite,
              snapshot.debtBase.isFinite,
              snapshot.debtBase >= 0,
              supportedCurrencies.contains(snapshot.currencyCode),
              snapshot.transactions.count <= 100_000,
              snapshot.transactions.allSatisfy({ transaction in
                  transaction.amount.isFinite
                      && transaction.amount > 0
                      && transaction.category.count <= 1_000
                      && transaction.note.count <= 10_000
              })
        else {
            throw SnapshotBackupError.invalidSnapshot
        }
    }

    private static func archiveTimestamp(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyyMMdd-HHmmss-SSS"
        return formatter.string(from: date)
    }

    private static func pruneBackups(in directory: URL, retaining retainedCount: Int) throws {
        let fileManager = FileManager.default
        let backups = try fileManager.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        )
        .filter { $0.pathExtension.lowercased() == "json" }
        .sorted { $0.lastPathComponent < $1.lastPathComponent }

        for backup in backups.prefix(max(backups.count - max(retainedCount, 0), 0)) {
            try fileManager.removeItem(at: backup)
        }
    }
}
