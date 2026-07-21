import SwiftUI

struct AddTransactionView: View {
    @EnvironmentObject private var store: FinanceStore
    @Environment(\.dismiss) private var dismiss

    @State private var kind: TransactionKind = .expense
    @State private var amount = 0.0
    @State private var category = TransactionKind.expense.categories[0]
    @State private var note = ""
    @State private var date = Date()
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

                DatePicker("发生日期", selection: $date, displayedComponents: [.date, .hourAndMinute])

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
                        note: note,
                        date: date
                    )
                    dismiss()
                } label: {
                    Label("记入台账", systemImage: "checkmark")
                }
                .buttonStyle(.borderedProminent)
                .disabled(!amount.isFinite || amount <= 0)
                .keyboardShortcut(.defaultAction)
            }
            .padding(20)
        }
        .frame(width: 460, height: 410)
        .onAppear { amountFocused = true }
        .onChange(of: kind) { _, newKind in
            category = newKind.categories[0]
        }
    }
}

struct FinanceSettingsView: View {
    @EnvironmentObject private var store: FinanceStore
    @Environment(\.dismiss) private var dismiss

    @State private var monthlyIncome: Double
    @State private var monthlyExpense: Double
    @State private var currentBalance: Double
    @State private var currencyCode: String

    private let currencies = ["CNY", "USD", "HKD", "EUR", "JPY", "GBP"]

    init(
        initialIncome: Double,
        initialExpense: Double,
        initialBalance: Double,
        initialCurrency: String
    ) {
        _monthlyIncome = State(initialValue: initialIncome)
        _monthlyExpense = State(initialValue: initialExpense)
        _currentBalance = State(initialValue: initialBalance)
        _currencyCode = State(initialValue: initialCurrency)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("月度财务设置")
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
                Section("基础数据") {
                    TextField("月度收入", value: $monthlyIncome, format: .number.precision(.fractionLength(0...2)))
                    TextField("月度支出", value: $monthlyExpense, format: .number.precision(.fractionLength(0...2)))
                    TextField("当前总存款", value: $currentBalance, format: .number.precision(.fractionLength(0...2)))
                    Picker("货币", selection: $currencyCode) {
                        ForEach(currencies, id: \.self) { code in
                            Text(code).tag(code)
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
                        currentBalance: currentBalance,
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
        .frame(width: 500, height: 520)
    }

    private var isValid: Bool {
        monthlyIncome.isFinite && monthlyIncome >= 0
            && monthlyExpense.isFinite && monthlyExpense >= 0
            && currentBalance.isFinite
    }

    private func perSecond(_ monthlyValue: Double) -> Double {
        monthlyValue / FinancialEngine.secondsInMonth(containing: Date())
    }
}
