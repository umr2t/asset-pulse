import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct AddTransactionView: View {
    @EnvironmentObject private var store: FinanceStore
    @Environment(\.dismiss) private var dismiss

    @State private var kind: TransactionKind = .expense
    @State private var amount = 0.0
    @State private var category = TransactionKind.expense.categories[0]
    @State private var note = ""
    @FocusState private var amountFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("追加一笔收支")
                    .font(.title2.weight(.semibold))
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                }
                .buttonStyle(.plain)
                .help("关闭")
            }
            .padding(20)

            Divider()

            Form {
                Picker("类型", selection: $kind) {
                    ForEach(TransactionKind.allCases) { item in
                        Label(item.title, systemImage: item.icon).tag(item)
                    }
                }
                .pickerStyle(.segmented)

                TextField("金额", value: $amount, format: .number.precision(.fractionLength(0...2)))
                    .focused($amountFocused)

                Picker("分类", selection: $category) {
                    ForEach(kind.categories, id: \.self) { item in
                        Text(item).tag(item)
                    }
                }

                TextField("备注", text: $note, prompt: Text("可选"))
            }
            .formStyle(.grouped)
            .padding(.horizontal, 4)

            Divider()

            HStack {
                Spacer()
                Button("取消") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button {
                    store.addTransaction(
                        kind: kind,
                        amount: amount,
                        category: category,
                        note: note
                    )
                    dismiss()
                } label: {
                    Label("立即入账", systemImage: "checkmark")
                }
                .buttonStyle(.borderedProminent)
                .disabled(!amount.isFinite || amount <= 0)
                .keyboardShortcut(.defaultAction)
            }
            .padding(20)
        }
        .frame(width: 460, height: 360)
        .onAppear { amountFocused = true }
        .onChange(of: kind) { _, newKind in
            category = newKind.categories[0]
        }
    }

}

struct ScheduledTransactionView: View {
    @EnvironmentObject private var store: FinanceStore
    @Environment(\.dismiss) private var dismiss

    @State private var kind: TransactionKind = .expense
    @State private var amount = 0.0
    @State private var category = TransactionKind.expense.categories[0]
    @State private var note = ""
    @State private var startDate = Date().addingTimeInterval(3_600)
    @State private var isRecurring = false
    @State private var recurrence: ScheduleRecurrence = .weekly
    @State private var weekdays = Set<Int>()
    @FocusState private var amountFocused: Bool

    private let recurrenceOptions: [ScheduleRecurrence] = [.daily, .weekly, .monthly, .yearly]
    private let weekdayOptions = [(2, "一"), (3, "二"), (4, "三"), (5, "四"), (6, "五"), (7, "六"), (1, "日")]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("预约入账")
                        .font(.title2.weight(.semibold))
                    Text("未来发生时自动计入资产")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                }
                .buttonStyle(.plain)
                .help("关闭")
            }
            .padding(20)

            Divider()

            Form {
                Picker("类型", selection: $kind) {
                    ForEach(TransactionKind.allCases) { item in
                        Label(item.title, systemImage: item.icon).tag(item)
                    }
                }
                .pickerStyle(.segmented)

                TextField("金额", value: $amount, format: .number.precision(.fractionLength(0...2)))
                    .focused($amountFocused)

                Picker("分类", selection: $category) {
                    ForEach(kind.categories, id: \.self) { item in
                        Text(item).tag(item)
                    }
                }

                DatePicker(
                    isRecurring ? "首次发生时间" : "发生时间",
                    selection: $startDate,
                    in: Date()...,
                    displayedComponents: [.date, .hourAndMinute]
                )

                Toggle("周期预约", isOn: $isRecurring)

                if isRecurring {
                    Picker("周期", selection: $recurrence) {
                        ForEach(recurrenceOptions) { item in
                            Text(item.title).tag(item)
                        }
                    }

                    if recurrence == .weekly {
                        LabeledContent("重复星期") {
                            HStack(spacing: 5) {
                                ForEach(weekdayOptions, id: \.0) { value, title in
                                    Button(title) {
                                        if weekdays.contains(value) {
                                            weekdays.remove(value)
                                        } else {
                                            weekdays.insert(value)
                                        }
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
                                    .tint(weekdays.contains(value) ? Color.signalBlue : Color.secondary)
                                }
                            }
                        }
                    }
                }

                TextField("备注", text: $note, prompt: Text("可选"))
            }
            .formStyle(.grouped)
            .padding(.horizontal, 4)

            Divider()

            HStack {
                Spacer()
                Button("取消") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button {
                    store.addScheduledTransaction(
                        kind: kind,
                        amount: amount,
                        category: category,
                        note: note,
                        startDate: startDate,
                        recurrence: isRecurring ? recurrence : .once,
                        weekdays: Array(weekdays)
                    )
                    dismiss()
                } label: {
                    Label("创建预约", systemImage: isRecurring ? "repeat" : "calendar.badge.plus")
                }
                .buttonStyle(.borderedProminent)
                .disabled(!isValid)
                .keyboardShortcut(.defaultAction)
            }
            .padding(20)
        }
        .frame(width: 520, height: isRecurring && recurrence == .weekly ? 570 : 520)
        .onAppear {
            amountFocused = true
            if weekdays.isEmpty {
                weekdays.insert(Calendar.autoupdatingCurrent.component(.weekday, from: startDate))
            }
        }
        .onChange(of: kind) { _, newKind in
            category = newKind.categories[0]
        }
    }

    private var isValid: Bool {
        amount.isFinite && amount > 0
            && startDate > Date()
            && (!isRecurring || recurrence != .weekly || !weekdays.isEmpty)
    }
}

struct EditTransactionView: View {
    @EnvironmentObject private var store: FinanceStore
    @Environment(\.dismiss) private var dismiss

    let transaction: LedgerTransaction

    @State private var kind: TransactionKind
    @State private var amount: Double
    @State private var category: String
    @State private var note: String
    @State private var startDate: Date
    @State private var isRecurring: Bool
    @State private var recurrence: ScheduleRecurrence
    @State private var weekdays: Set<Int>
    @State private var validationMessage: String?
    @FocusState private var amountFocused: Bool

    private let editsActiveSchedule: Bool
    private let earliestStartDate: Date
    private let recurrenceOptions: [ScheduleRecurrence] = [.daily, .weekly, .monthly, .yearly]
    private let weekdayOptions = [(2, "一"), (3, "二"), (4, "三"), (5, "四"), (6, "五"), (7, "六"), (1, "日")]

    init(transaction: LedgerTransaction, referenceDate: Date = Date()) {
        self.transaction = transaction
        let isActiveSchedule = transaction.isScheduled
            && (transaction.scheduleRecurrence != .once || transaction.date > referenceDate)
        editsActiveSchedule = isActiveSchedule
        earliestStartDate = referenceDate.addingTimeInterval(60)

        let nextDate = FinancialEngine.nextScheduledOccurrence(
            for: transaction,
            after: referenceDate
        )?.date
        let proposedStart = max(
            nextDate ?? referenceDate.addingTimeInterval(3_600),
            referenceDate.addingTimeInterval(60)
        )
        var initialWeekdays = Set(transaction.scheduleWeekdays)
        if transaction.scheduleRecurrence == .weekly && initialWeekdays.isEmpty {
            initialWeekdays.insert(Calendar.autoupdatingCurrent.component(.weekday, from: proposedStart))
        }

        _kind = State(initialValue: transaction.kind)
        _amount = State(initialValue: transaction.amount)
        _category = State(initialValue: transaction.category)
        _note = State(initialValue: transaction.note)
        _startDate = State(initialValue: proposedStart)
        _isRecurring = State(initialValue: isActiveSchedule && transaction.scheduleRecurrence != .once)
        _recurrence = State(initialValue: transaction.scheduleRecurrence == .once ? .weekly : transaction.scheduleRecurrence)
        _weekdays = State(initialValue: initialWeekdays)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(editsActiveSchedule ? "编辑预约计划" : "编辑流水")
                        .font(.title2.weight(.semibold))
                    if editsActiveSchedule {
                        Text("从下一次发生起更新")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Text(transaction.date, format: .dateTime.year().month().day().hour().minute())
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                }
                .buttonStyle(.plain)
                .help("关闭")
            }
            .padding(20)

            Divider()

            Form {
                Picker("类型", selection: $kind) {
                    ForEach(TransactionKind.allCases) { item in
                        Label(item.title, systemImage: item.icon).tag(item)
                    }
                }
                .pickerStyle(.segmented)

                TextField("金额", value: $amount, format: .number.precision(.fractionLength(0...2)))
                    .focused($amountFocused)

                Picker("分类", selection: $category) {
                    ForEach(categoryOptions, id: \.self) { item in
                        Text(item).tag(item)
                    }
                }

                if editsActiveSchedule {
                    DatePicker(
                        isRecurring ? "下次发生时间" : "发生时间",
                        selection: $startDate,
                        in: earliestStartDate...,
                        displayedComponents: [.date, .hourAndMinute]
                    )

                    Toggle("周期预约", isOn: $isRecurring)

                    if isRecurring {
                        Picker("周期", selection: $recurrence) {
                            ForEach(recurrenceOptions) { item in
                                Text(item.title).tag(item)
                            }
                        }

                        if recurrence == .weekly {
                            LabeledContent("重复星期") {
                                HStack(spacing: 5) {
                                    ForEach(weekdayOptions, id: \.0) { value, title in
                                        Button(title) {
                                            if weekdays.contains(value) {
                                                weekdays.remove(value)
                                            } else {
                                                weekdays.insert(value)
                                            }
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.small)
                                        .tint(weekdays.contains(value) ? Color.signalBlue : Color.secondary)
                                    }
                                }
                            }
                        }
                    }
                }

                TextField("备注", text: $note, prompt: Text("可选"))

                if let validationMessage {
                    Label(validationMessage, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(Color.expenseCoral)
                }
            }
            .formStyle(.grouped)
            .padding(.horizontal, 4)

            Divider()

            HStack {
                Spacer()
                Button("取消") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(action: save) {
                    Label("保存修改", systemImage: "checkmark")
                }
                .buttonStyle(.borderedProminent)
                .disabled(!isValid)
                .keyboardShortcut(.defaultAction)
            }
            .padding(20)
        }
        .frame(width: 520, height: editsActiveSchedule ? (isRecurring && recurrence == .weekly ? 590 : 540) : 390)
        .onAppear { amountFocused = true }
        .onChange(of: kind) { _, newKind in
            category = newKind.categories[0]
        }
        .onChange(of: startDate) { _, _ in validationMessage = nil }
    }

    private var categoryOptions: [String] {
        var options = kind.categories
        if !category.isEmpty && !options.contains(category) {
            options.append(category)
        }
        return options
    }

    private var isValid: Bool {
        amount.isFinite && amount > 0
            && (!editsActiveSchedule || startDate > Date())
            && (!editsActiveSchedule || !isRecurring || recurrence != .weekly || !weekdays.isEmpty)
    }

    private func save() {
        let saved: Bool
        if editsActiveSchedule {
            saved = store.updateScheduledTransaction(
                id: transaction.id,
                kind: kind,
                amount: amount,
                category: category,
                note: note,
                startDate: startDate,
                recurrence: isRecurring ? recurrence : .once,
                weekdays: Array(weekdays)
            )
        } else {
            saved = store.updateRecordedTransaction(
                id: transaction.id,
                kind: kind,
                amount: amount,
                category: category,
                note: note
            )
        }

        if saved {
            dismiss()
        } else {
            validationMessage = editsActiveSchedule ? "预约时间需晚于当前时间" : "当前无法保存修改"
        }
    }
}

struct FinanceSettingsView: View {
    @EnvironmentObject private var store: FinanceStore
    @Environment(\.dismiss) private var dismiss

    @State private var monthlyIncome: Double
    @State private var monthlyExpense: Double
    @State private var annualReturnPercent: Double
    @State private var currentSavings: Double
    @State private var currentDebt: Double
    @State private var currencyCode: String
    @State private var backupAlert: BackupAlert?

    private let currencies = ["CNY", "USD", "HKD", "EUR", "JPY", "GBP"]

    init(
        initialIncome: Double,
        initialExpense: Double,
        initialAnnualReturnRate: Double,
        initialSavings: Double,
        initialDebt: Double,
        initialCurrency: String
    ) {
        _monthlyIncome = State(initialValue: initialIncome)
        _monthlyExpense = State(initialValue: initialExpense)
        _annualReturnPercent = State(initialValue: initialAnnualReturnRate * 100)
        _currentSavings = State(initialValue: initialSavings)
        _currentDebt = State(initialValue: initialDebt)
        _currencyCode = State(initialValue: initialCurrency)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("财务设置")
                    .font(.title2.weight(.semibold))
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                }
                .buttonStyle(.plain)
                .help("关闭")
            }
            .padding(20)

            Divider()

            Form {
                Section("月度收支") {
                    TextField("月度收入", value: $monthlyIncome, format: .number.precision(.fractionLength(0...2)))
                    TextField("月度支出", value: $monthlyExpense, format: .number.precision(.fractionLength(0...2)))
                }

                Section("资产负债") {
                    TextField("当前总存款", value: $currentSavings, format: .number.precision(.fractionLength(0...2)))
                    TextField("当前总负债", value: $currentDebt, format: .number.precision(.fractionLength(0...2)))
                    LabeledContent("当前净资产") {
                        Text(AppFormat.currency(currentSavings - currentDebt, code: currencyCode, signed: true))
                            .monospacedDigit()
                            .foregroundStyle(currentSavings >= currentDebt ? Color.assetGreen : Color.expenseCoral)
                    }
                    Picker("货币", selection: $currencyCode) {
                        ForEach(currencies, id: \.self) { code in
                            Text(code).tag(code)
                        }
                    }
                }

                Section("数据安全") {
                    HStack(spacing: 10) {
                        Button {
                            exportBackup()
                        } label: {
                            Label("导出备份", systemImage: "square.and.arrow.up")
                        }
                        .help("导出完整账本备份")

                        Button {
                            chooseBackupToRestore()
                        } label: {
                            Label("恢复备份", systemImage: "arrow.counterclockwise")
                        }
                        .help("从资产脉搏备份恢复账本")
                    }
                }

                Section("预测参数") {
                    TextField(
                        "投资年化收益（%）",
                        value: $annualReturnPercent,
                        format: .number.precision(.fractionLength(0...2))
                    )
                }

                Section("台账预测规律") {
                    if ledgerPatterns.isEmpty {
                        Text("尚未识别")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(Array(ledgerPatterns.prefix(5))) { pattern in
                            LabeledContent(pattern.note.isEmpty ? pattern.category : pattern.note) {
                                Text(
                                    "\(pattern.recurrence.title) "
                                        + AppFormat.currency(
                                            pattern.kind == .income ? pattern.amount : -pattern.amount,
                                            code: currencyCode,
                                            signed: true
                                        )
                                )
                                .monospacedDigit()
                                .foregroundStyle(pattern.kind == .income ? Color.assetGreen : Color.expenseCoral)
                            }
                        }
                    }
                }

                Section("实时速率") {
                    LabeledContent("每秒收入") {
                        Text(AppFormat.rateCurrency(perSecond(monthlyIncome), code: currencyCode))
                            .monospacedDigit()
                    }
                    LabeledContent("每秒支出") {
                        Text(AppFormat.rateCurrency(perSecond(monthlyExpense), code: currencyCode))
                            .monospacedDigit()
                    }
                    LabeledContent("每秒净变化") {
                        let net = perSecond(monthlyIncome - monthlyExpense)
                        Text(AppFormat.rateCurrency(net, code: currencyCode, signed: true))
                            .monospacedDigit()
                            .foregroundStyle(net >= 0 ? Color.assetGreen : Color.expenseCoral)
                    }
                }
            }
            .formStyle(.grouped)

            Divider()

            HStack {
                Spacer()
                Button("取消") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button {
                    store.updateConfiguration(
                        monthlyIncome: monthlyIncome,
                        monthlyExpense: monthlyExpense,
                        annualReturnRate: annualReturnPercent / 100,
                        currentSavings: currentSavings,
                        currentDebt: currentDebt,
                        currencyCode: currencyCode
                    )
                    dismiss()
                } label: {
                    Label("保存", systemImage: "checkmark")
                }
                .buttonStyle(.borderedProminent)
                .disabled(!isValid)
                .keyboardShortcut(.defaultAction)
            }
            .padding(20)
        }
        .frame(width: 500, height: 700)
        .alert(item: $backupAlert) { alert in
            switch alert {
            case let .confirmRestore(fileURL):
                Alert(
                    title: Text("恢复此备份？"),
                    message: Text("当前账本会先保存为自动备份，再替换为所选文件。"),
                    primaryButton: .destructive(Text("恢复")) {
                        restoreBackup(from: fileURL)
                    },
                    secondaryButton: .cancel(Text("取消"))
                )
            case let .message(title, message):
                Alert(
                    title: Text(title),
                    message: Text(message),
                    dismissButton: .default(Text("好"))
                )
            }
        }
    }

    private var isValid: Bool {
        monthlyIncome.isFinite && monthlyIncome >= 0
            && monthlyExpense.isFinite && monthlyExpense >= 0
            && annualReturnPercent.isFinite && annualReturnPercent >= -99 && annualReturnPercent <= 1_000
            && currentSavings.isFinite && currentSavings >= 0
            && currentDebt.isFinite && currentDebt >= 0
    }

    private var ledgerPatterns: [LedgerPattern] {
        FinancialEngine.recurringLedgerPatterns(for: store.snapshot, at: Date())
    }

    private func perSecond(_ monthlyValue: Double) -> Double {
        monthlyValue / FinancialEngine.secondsInMonth(containing: Date())
    }

    private func exportBackup() {
        let panel = NSSavePanel()
        panel.title = "导出资产脉搏备份"
        panel.allowedContentTypes = [.json]
        panel.canCreateDirectories = true
        panel.nameFieldStringValue = SnapshotBackup.defaultFilename()

        guard panel.runModal() == .OK, let fileURL = panel.url else { return }
        do {
            try store.exportBackup(to: fileURL)
            backupAlert = .message("备份已导出", fileURL.lastPathComponent)
        } catch {
            backupAlert = .message("导出失败", error.localizedDescription)
        }
    }

    private func chooseBackupToRestore() {
        let panel = NSOpenPanel()
        panel.title = "选择资产脉搏备份"
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false

        guard panel.runModal() == .OK, let fileURL = panel.url else { return }
        backupAlert = .confirmRestore(fileURL)
    }

    private func restoreBackup(from fileURL: URL) {
        do {
            try store.restoreBackup(from: fileURL)
            let position = store.position()
            monthlyIncome = store.snapshot.monthlyIncome
            monthlyExpense = store.snapshot.monthlyExpense
            annualReturnPercent = store.snapshot.annualReturnRate * 100
            currentSavings = position.savings
            currentDebt = position.debt
            currencyCode = store.snapshot.currencyCode
            backupAlert = .message("备份已恢复", "当前账本已更新，恢复前的数据已自动保留。")
        } catch {
            backupAlert = .message("恢复失败", error.localizedDescription)
        }
    }

    private enum BackupAlert: Identifiable {
        case confirmRestore(URL)
        case message(String, String)

        var id: String {
            switch self {
            case let .confirmRestore(fileURL):
                "restore-\(fileURL.path)"
            case let .message(title, message):
                "message-\(title)-\(message)"
            }
        }
    }
}
