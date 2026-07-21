import Charts
import SwiftUI

struct DashboardView: View {
    @EnvironmentObject private var store: FinanceStore
    let now: Date
    let onAddTransaction: () -> Void
    let onOpenSettings: () -> Void

    private var balance: Double { store.balance(at: now) }
    private var incomePerSecond: Double { store.incomePerSecond(at: now) }
    private var expensePerSecond: Double { store.expensePerSecond(at: now) }
    private var netPerSecond: Double { incomePerSecond - expensePerSecond }
    private var progress: Double { FinancialEngine.monthProgress(at: now) }
    private var ledgerSummary: MonthlyLedgerSummary { store.ledgerSummary(containing: now) }
    private var currency: String { store.snapshot.currencyCode }
    private var isFirstRun: Bool {
        store.snapshot.monthlyIncome == 0
            && store.snapshot.monthlyExpense == 0
            && abs(balance) < 0.0001
            && store.snapshot.transactions.isEmpty
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                if isFirstRun {
                    firstRunActions
                }
                topPanels
                metrics
                charts
                recentTransactions
            }
            .padding(24)
            .frame(maxWidth: 1440, alignment: .leading)
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .navigationTitle("资产总览")
    }

    private var firstRunActions: some View {
        HStack(spacing: 16) {
            Image(systemName: "chart.line.uptrend.xyaxis.circle.fill")
                .font(.system(size: 30))
                .foregroundStyle(Color.signalBlue)

            VStack(alignment: .leading, spacing: 3) {
                Text("建立第一份资产快照")
                    .font(.headline)
                Text("当前还没有财务数据")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button(action: onAddTransaction) {
                Label("记第一笔流水", systemImage: "plus")
            }

            Button(action: onOpenSettings) {
                Label("设置月度数据", systemImage: "slider.horizontal.3")
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .background(Color.signalBlue.opacity(0.07))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Color.signalBlue.opacity(0.18), lineWidth: 1)
        }
    }

    private var header: some View {
        HStack(alignment: .lastTextBaseline) {
            VStack(alignment: .leading, spacing: 4) {
                Text("资产总览")
                    .font(.system(size: 26, weight: .semibold))
                Text(AppFormat.fullDate.string(from: now))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Label("本地持久化", systemImage: "internaldrive.fill")
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
        }
    }

    private var topPanels: some View {
        HStack(alignment: .top, spacing: 16) {
            balancePanel
                .frame(maxWidth: .infinity)
            monthPanel
                .frame(width: 330)
        }
    }

    private var balancePanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label(balance >= 0 ? "实时净资产" : "实时净负债", systemImage: "waveform.path.ecg")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Circle()
                    .fill(balance >= 0 ? Color.assetGreen : Color.expenseCoral)
                    .frame(width: 8, height: 8)
            }

            Text(AppFormat.liveCurrency(balance, code: currency))
                .font(.system(size: 40, weight: .bold, design: .rounded))
                .foregroundStyle(balance >= 0 ? Color.primary : Color.expenseCoral)
                .contentTransition(.numericText(value: balance))
                .lineLimit(1)
                .minimumScaleFactor(0.65)

            HStack(spacing: 22) {
                BalanceDatum(
                    title: "资产",
                    value: AppFormat.currency(max(balance, 0), code: currency),
                    color: .assetGreen
                )
                BalanceDatum(
                    title: "负债",
                    value: AppFormat.currency(max(-balance, 0), code: currency),
                    color: .expenseCoral
                )
                BalanceDatum(
                    title: "每秒净变化",
                    value: AppFormat.rateCurrency(netPerSecond, code: currency, signed: true),
                    color: netPerSecond >= 0 ? .signalBlue : .expenseCoral
                )
            }
        }
        .panelStyle()
    }

    private var monthPanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("本月进度", systemImage: "calendar")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text(progress, format: .percent.precision(.fractionLength(1)))
                    .font(.subheadline.monospacedDigit().weight(.semibold))
            }

            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.secondary.opacity(0.14))
                    Capsule()
                        .fill(Color.accentGold)
                        .frame(width: max(proxy.size.width * progress, 4))
                }
            }
            .frame(height: 8)

            MonthRow(
                label: "连续收入",
                value: AppFormat.currency(store.snapshot.monthlyIncome * progress, code: currency),
                color: .assetGreen
            )
            MonthRow(
                label: "连续支出",
                value: AppFormat.currency(store.snapshot.monthlyExpense * progress, code: currency),
                color: .expenseCoral
            )
            MonthRow(
                label: "单笔净额",
                value: AppFormat.currency(ledgerSummary.net, code: currency, signed: true),
                color: ledgerSummary.net >= 0 ? .signalBlue : .expenseCoral
            )
        }
        .panelStyle()
    }

    private var metrics: some View {
        HStack(spacing: 12) {
            MetricCard(
                title: "月度收入",
                value: AppFormat.currency(store.snapshot.monthlyIncome, code: currency),
                detail: "每秒 \(AppFormat.rateCurrency(incomePerSecond, code: currency))",
                icon: "arrow.down.left",
                color: .assetGreen
            )
            MetricCard(
                title: "月度支出",
                value: AppFormat.currency(store.snapshot.monthlyExpense, code: currency),
                detail: "每秒 \(AppFormat.rateCurrency(expensePerSecond, code: currency))",
                icon: "arrow.up.right",
                color: .expenseCoral
            )
            MetricCard(
                title: "月度净流入",
                value: AppFormat.currency(store.snapshot.monthlyIncome - store.snapshot.monthlyExpense, code: currency, signed: true),
                detail: netPerSecond >= 0 ? "现金流为正" : "现金流为负",
                icon: "equal.circle",
                color: .signalBlue
            )
            MetricCard(
                title: "本月单笔流水",
                value: "\(store.snapshot.transactions.filter { Calendar.autoupdatingCurrent.isDate($0.date, equalTo: now, toGranularity: .month) }.count) 笔",
                detail: "净额 \(AppFormat.currency(ledgerSummary.net, code: currency, signed: true))",
                icon: "list.number",
                color: .accentGold
            )
        }
    }

    private var charts: some View {
        HStack(alignment: .top, spacing: 16) {
            projectionChart
                .frame(maxWidth: .infinity)
            compositionChart
                .frame(width: 370)
        }
    }

    private var projectionChart: some View {
        let points = FinancialEngine.projections(for: store.snapshot, at: now)
        return VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text("未来 6 个月")
                    .font(.headline)
                Text("按当前月度现金流预测")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Chart(points) { point in
                AreaMark(
                    x: .value("日期", point.date),
                    y: .value("余额", point.balance)
                )
                .foregroundStyle(Color.signalBlue.opacity(0.12))

                LineMark(
                    x: .value("日期", point.date),
                    y: .value("余额", point.balance)
                )
                .foregroundStyle(Color.signalBlue)
                .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))

                PointMark(
                    x: .value("日期", point.date),
                    y: .value("余额", point.balance)
                )
                .foregroundStyle(Color.signalBlue)
            }
            .chartYAxis {
                AxisMarks(position: .leading) { value in
                    AxisGridLine().foregroundStyle(Color.secondary.opacity(0.12))
                    AxisValueLabel {
                        if let amount = value.as(Double.self) {
                            Text(AppFormat.compactCurrency(amount, code: currency))
                        }
                    }
                }
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .month)) { value in
                    AxisValueLabel(format: .dateTime.month(.abbreviated))
                }
            }
            .chartYScale(domain: projectionDomain(points))
            .frame(height: 230)
        }
        .panelStyle()
    }

    private var compositionChart: some View {
        let rows: [(String, Double, Color)] = [
            ("计划收入", store.snapshot.monthlyIncome, .assetGreen),
            ("计划支出", store.snapshot.monthlyExpense, .expenseCoral),
            ("单笔收入", ledgerSummary.income, .signalBlue),
            ("单笔支出", ledgerSummary.expense, .accentGold)
        ]

        return VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text("本月收支结构")
                    .font(.headline)
                Text("月度计划与单笔流水")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Chart(Array(rows.enumerated()), id: \.offset) { _, row in
                BarMark(
                    x: .value("金额", row.1),
                    y: .value("项目", row.0)
                )
                .foregroundStyle(row.2)
                .cornerRadius(3)
                .annotation(position: .trailing, alignment: .leading) {
                    Text(AppFormat.compactCurrency(row.1, code: currency))
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
            .chartXAxis {
                AxisMarks { value in
                    AxisGridLine().foregroundStyle(Color.secondary.opacity(0.12))
                    AxisValueLabel {
                        if let amount = value.as(Double.self) {
                            Text(AppFormat.compactCurrency(amount, code: currency))
                        }
                    }
                }
            }
            .frame(height: 230)
        }
        .panelStyle()
    }

    private var recentTransactions: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("最近流水")
                    .font(.headline)
                Spacer()
                Text("最近 \(min(store.snapshot.transactions.count, 5)) 笔")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if store.snapshot.transactions.isEmpty {
                HStack(spacing: 10) {
                    Image(systemName: "tray")
                        .foregroundStyle(.secondary)
                    Text("暂无单笔流水")
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                .padding(.vertical, 14)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(store.snapshot.transactions.prefix(5).enumerated()), id: \.element.id) { index, transaction in
                        TransactionRow(transaction: transaction, currencyCode: currency)
                        if index < min(store.snapshot.transactions.count, 5) - 1 {
                            Divider().padding(.leading, 38)
                        }
                    }
                }
            }
        }
        .panelStyle()
    }

    private func projectionDomain(_ points: [ProjectionPoint]) -> ClosedRange<Double> {
        let values = points.map(\.balance) + [0]
        let lower = values.min() ?? 0
        let upper = values.max() ?? 1
        let span = max(upper - lower, max(abs(upper), 1) * 0.15)
        return (lower - span * 0.12)...(upper + span * 0.12)
    }
}

private struct BalanceDatum: View {
    let title: String
    let value: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.subheadline.monospacedDigit().weight(.semibold))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
    }
}

private struct MonthRow: View {
    let label: String
    let value: String
    let color: Color

    var body: some View {
        HStack {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(label).foregroundStyle(.secondary)
            Spacer()
            Text(value).font(.subheadline.monospacedDigit().weight(.medium))
        }
        .font(.subheadline)
    }
}

private struct MetricCard: View {
    let title: String
    let value: String
    let detail: String
    let icon: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: icon)
                    .foregroundStyle(color)
                Spacer()
            }
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title3.monospacedDigit().weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.72)
            Text(detail)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .panelStyle()
    }
}

struct TransactionRow: View {
    let transaction: LedgerTransaction
    let currencyCode: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: transaction.kind.icon)
                .font(.caption.weight(.bold))
                .foregroundStyle(transaction.kind == .income ? Color.assetGreen : Color.expenseCoral)
                .frame(width: 26, height: 26)
                .background((transaction.kind == .income ? Color.assetGreen : Color.expenseCoral).opacity(0.10))
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text(transaction.category)
                    .font(.subheadline.weight(.medium))
                Text(transaction.note.isEmpty ? AppFormat.shortDate.string(from: transaction.date) : transaction.note)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            Text(AppFormat.currency(transaction.signedAmount, code: currencyCode, signed: true))
                .font(.subheadline.monospacedDigit().weight(.semibold))
                .foregroundStyle(transaction.kind == .income ? Color.assetGreen : Color.expenseCoral)
        }
        .padding(.vertical, 8)
    }
}
