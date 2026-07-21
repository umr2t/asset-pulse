import SwiftUI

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

struct FinanceSettingsView: View {
    @EnvironmentObject private var store: FinanceStore
    @Environment(\.dismiss) private var dismiss

    @State private var monthlyIncome: Double
    @State private var monthlyExpense: Double
    @State private var annualReturnPercent: Double
    @State private var currentSavings: Double
    @State private var currentDebt: Double
    @State private var currencyCode: String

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
        .frame(width: 500, height: 680)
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
}
