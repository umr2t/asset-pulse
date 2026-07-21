import Charts
import SwiftUI

struct DashboardView: View {
    @EnvironmentObject private var store: FinanceStore
    @State private var projectionVisibleMonths = 6
    @State private var projectionScrollDate = Date()
    @State private var projectionDragAnchor: Date?

    let now: Date
    let tutorialStep: TutorialStep?
    let onAddTransaction: () -> Void
    let onOpenSettings: () -> Void

    private static let projectionRangeOptions = [1, 3, 6, 12, 24, 36, 60, 120, 240, 360]
    private static let projectionMaximumMonths = 360

    private var balance: Double { store.balance(at: now) }
    private var incomePerSecond: Double { store.incomePerSecond(at: now) }
    private var expensePerSecond: Double { store.expensePerSecond(at: now) }
    private var netPerSecond: Double { incomePerSecond - expensePerSecond }
    private var ledgerSummary: MonthlyLedgerSummary { store.ledgerSummary(containing: now) }
    private var currency: String { store.snapshot.currencyCode }
    private var calendar: Calendar { .autoupdatingCurrent }
    private var monthEnd: Date { calendar.dateInterval(of: .month, for: now)?.end ?? now }
    private var monthEndBalance: Double {
        FinancialEngine.projectedBalance(
            for: store.snapshot,
            from: now,
            to: monthEnd,
            calendar: calendar
        )
    }
    private var next30DayProjectedChange: Double {
        FinancialEngine.projectedChange(
            for: store.snapshot,
            from: now,
            overDays: 30,
            calendar: calendar
        )
    }
    private var activeScheduledPlans: [LedgerTransaction] {
        store.snapshot.transactions.filter {
            $0.isScheduled && FinancialEngine.nextScheduledOccurrence(for: $0, after: now, calendar: calendar) != nil
        }
    }
    private var remainingMonthScheduledOccurrences: [ScheduledOccurrence] {
        FinancialEngine.scheduledOccurrences(
            for: store.snapshot,
            after: now,
            through: monthEnd,
            calendar: calendar
        )
    }
    private var remainingMonthScheduledNet: Double {
        remainingMonthScheduledOccurrences.reduce(0) { $0 + $1.signedAmount }
    }
    private var ledgerPatterns: [LedgerPattern] {
        FinancialEngine.recurringLedgerPatterns(for: store.snapshot, at: now, calendar: calendar)
    }
    private var currentMonthLedgerCount: Int {
        guard let month = calendar.dateInterval(of: .month, for: now) else { return 0 }
        let recordedCount = store.snapshot.transactions.filter {
            !$0.isScheduled && month.contains($0.date)
        }.count
        let scheduledCount = FinancialEngine.scheduledOccurrences(
            for: store.snapshot,
            after: month.start.addingTimeInterval(-0.001),
            through: now,
            calendar: calendar
        ).count
        return recordedCount + scheduledCount
    }
    private var daysUntilMonthEnd: Int {
        let today = calendar.startOfDay(for: now)
        return max(calendar.dateComponents([.day], from: today, to: monthEnd).day ?? 0, 0)
    }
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
            if store.isTutorialActive {
                Label("教程示例数据", systemImage: "sparkles")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.signalBlue)
            } else {
                Label("本地持久化", systemImage: "internaldrive.fill")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
            }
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
        .tutorialHighlight(tutorialStep == .liveBalance)
    }

    private var monthPanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label(monthEndBalance >= 0 ? "月底预计净资产" : "月底预计净负债", systemImage: "calendar.badge.clock")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text("\(daysUntilMonthEnd) 天后")
                    .font(.caption.monospacedDigit().weight(.medium))
                    .foregroundStyle(.secondary)
            }

            Text(AppFormat.liveCurrency(monthEndBalance, code: currency))
                .font(.system(size: 25, weight: .bold, design: .rounded))
                .foregroundStyle(monthEndBalance >= 0 ? Color.primary : Color.expenseCoral)
                .contentTransition(.numericText(value: monthEndBalance))
                .lineLimit(1)
                .minimumScaleFactor(0.72)

            MonthRow(
                label: "未来 30 天预计净变化",
                value: AppFormat.currency(next30DayProjectedChange, code: currency, signed: true),
                color: next30DayProjectedChange >= 0 ? .assetGreen : .expenseCoral
            )
            MonthRow(
                label: "本月待执行预约（\(remainingMonthScheduledOccurrences.count) 笔）",
                value: AppFormat.currency(remainingMonthScheduledNet, code: currency, signed: true),
                color: remainingMonthScheduledNet >= 0 ? .signalBlue : .expenseCoral
            )
            MonthRow(
                label: "投资年化收益",
                value: String(format: "%.2f%%", store.snapshot.annualReturnRate * 100),
                color: .accentGold
            )
        }
        .panelStyle()
        .tutorialHighlight(tutorialStep == .monthOutlook)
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
                value: "\(currentMonthLedgerCount) 笔",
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
        let visibleEnd = projectionVisibleEnd
        let points = FinancialEngine.projectionPoints(
            for: store.snapshot,
            at: now,
            range: DateInterval(start: projectionScrollDate, end: visibleEnd),
            pointCount: projectionPointCount,
            calendar: calendar
        )
        let markerStride = max(1, Int(ceil(Double(points.count - 1) / 12)))
        let domain = projectionDomain(points)
        let scheduledOccurrences = chartScheduledOccurrences(from: projectionScrollDate, through: visibleEnd)
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("现金流预测")
                        .font(.headline)
                    Text(
                        "计划 \(AppFormat.currency(store.snapshot.monthlyIncome - store.snapshot.monthlyExpense, code: currency, signed: true))"
                            + " · 规律 \(ledgerPatterns.count) 项"
                            + " · 预约计划 \(activeScheduledPlans.count) 项"
                            + " · 年化 \(String(format: "%.2f%%", store.snapshot.annualReturnRate * 100))"
                    )
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                HStack(spacing: 5) {
                    Text(projectionRangeTitle)
                        .font(.caption.monospacedDigit().weight(.medium))
                        .foregroundStyle(.secondary)
                        .frame(minWidth: 54)

                    Button {
                        zoomProjection(inward: true)
                    } label: {
                        Image(systemName: "plus.magnifyingglass")
                    }
                    .buttonStyle(.borderless)
                    .disabled(projectionVisibleMonths == Self.projectionRangeOptions.first)
                    .help("放大时间范围")

                    Button {
                        zoomProjection(inward: false)
                    } label: {
                        Image(systemName: "minus.magnifyingglass")
                    }
                    .buttonStyle(.borderless)
                    .disabled(projectionVisibleMonths == Self.projectionRangeOptions.last)
                    .help("缩小时间范围")

                    Button {
                        resetProjectionViewport()
                    } label: {
                        Image(systemName: "arrow.counterclockwise")
                    }
                    .buttonStyle(.borderless)
                    .help("恢复未来 6 个月")
                }
            }

            Chart {
                ForEach(Array(points.enumerated()), id: \.offset) { index, point in
                    AreaMark(
                        x: .value("日期", point.date),
                        yStart: .value("绘图区底部", domain.lowerBound),
                        yEnd: .value("余额", point.balance)
                    )
                    .foregroundStyle(
                        .linearGradient(
                            colors: [Color.signalBlue.opacity(0.14), Color.signalBlue.opacity(0.01)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                    LineMark(
                        x: .value("日期", point.date),
                        y: .value("余额", point.balance)
                    )
                    .foregroundStyle(Color.signalBlue)
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))

                    if index.isMultiple(of: markerStride) || index == points.count - 1 {
                        PointMark(
                            x: .value("日期", point.date),
                            y: .value("余额", point.balance)
                        )
                        .foregroundStyle(Color.signalBlue)
                        .symbolSize(20)
                    }
                }

                ForEach(scheduledOccurrences) { occurrence in
                    if occurrence.transaction.scheduleRecurrence == .once {
                        RuleMark(x: .value("预约日期", occurrence.date))
                            .foregroundStyle(
                                (occurrence.transaction.kind == .income ? Color.assetGreen : Color.expenseCoral)
                                    .opacity(0.32)
                            )
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    }

                    PointMark(
                        x: .value("预约日期", occurrence.date),
                        y: .value(
                            "预约后余额",
                            FinancialEngine.projectedBalance(
                                for: store.snapshot,
                                from: now,
                                to: occurrence.date,
                                calendar: calendar
                            )
                        )
                    )
                    .foregroundStyle(
                        occurrence.transaction.kind == .income ? Color.assetGreen : Color.expenseCoral
                    )
                    .symbolSize(45)
                }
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
                AxisMarks(values: .automatic(desiredCount: 6)) { value in
                    if projectionVisibleMonths <= 3 {
                        AxisValueLabel(format: .dateTime.month(.twoDigits).day())
                    } else if projectionVisibleMonths <= 12 {
                        AxisValueLabel(format: .dateTime.month(.abbreviated))
                    } else {
                        AxisValueLabel(format: .dateTime.year().month(.twoDigits))
                    }
                }
            }
            .chartXScale(domain: projectionScrollDate...visibleEnd)
            .chartYScale(domain: domain)
            .chartOverlay { _ in
                GeometryReader { geometry in
                    Rectangle()
                        .fill(.clear)
                        .contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 4)
                                .onChanged { value in
                                    let anchor = projectionDragAnchor ?? projectionScrollDate
                                    if projectionDragAnchor == nil {
                                        projectionDragAnchor = anchor
                                    }
                                    let anchorEnd = calendar.date(
                                        byAdding: .month,
                                        value: projectionVisibleMonths,
                                        to: anchor
                                    ) ?? anchor.addingTimeInterval(Double(projectionVisibleMonths) * 2_629_746)
                                    let duration = anchorEnd.timeIntervalSince(anchor)
                                    let width = max(geometry.size.width, 1)
                                    let shift = -Double(value.translation.width / width) * duration
                                    projectionScrollDate = clampedProjectionStart(
                                        anchor.addingTimeInterval(shift),
                                        visibleMonths: projectionVisibleMonths
                                    )
                                }
                                .onEnded { _ in projectionDragAnchor = nil }
                        )
                }
            }
            .frame(height: 230)
        }
        .panelStyle()
        .tutorialHighlight(tutorialStep == .forecast)
    }

    private var compositionChart: some View {
        let rows: [(String, Double, Color)] = [
            ("计划收入", store.snapshot.monthlyIncome, .assetGreen),
            ("计划支出", store.snapshot.monthlyExpense, .expenseCoral),
            ("本月单笔收入合计", ledgerSummary.income, .signalBlue),
            ("本月单笔支出合计", ledgerSummary.expense, .accentGold)
        ]

        return VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text("本月收支结构")
                    .font(.headline)
                Text("月度计划与本月单笔流水合计")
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

    private var projectionEnd: Date {
        calendar.date(byAdding: .month, value: Self.projectionMaximumMonths, to: now) ?? now
    }

    private var projectionVisibleEnd: Date {
        calendar.date(byAdding: .month, value: projectionVisibleMonths, to: projectionScrollDate)
            ?? projectionScrollDate.addingTimeInterval(Double(projectionVisibleMonths) * 2_629_746)
    }

    private var projectionPointCount: Int {
        switch projectionVisibleMonths {
        case ...6: 32
        case ...12: 36
        case ...36: 40
        case ...120: 48
        default: 61
        }
    }

    private var projectionRangeTitle: String {
        switch projectionVisibleMonths {
        case 1: "1 个月"
        case let months where months < 12: "\(months) 个月"
        case let months where months.isMultiple(of: 12): "\(months / 12) 年"
        default: "\(projectionVisibleMonths) 个月"
        }
    }

    private func zoomProjection(inward: Bool) {
        guard let currentIndex = Self.projectionRangeOptions.firstIndex(of: projectionVisibleMonths) else { return }
        let nextIndex = inward ? currentIndex - 1 : currentIndex + 1
        guard Self.projectionRangeOptions.indices.contains(nextIndex) else { return }

        let nextMonths = Self.projectionRangeOptions[nextIndex]
        let center = calendar.date(
            byAdding: .month,
            value: projectionVisibleMonths / 2,
            to: projectionScrollDate
        ) ?? projectionScrollDate
        let candidate = calendar.date(byAdding: .month, value: -(nextMonths / 2), to: center) ?? now
        projectionVisibleMonths = nextMonths
        projectionScrollDate = clampedProjectionStart(candidate, visibleMonths: nextMonths)
    }

    private func resetProjectionViewport() {
        projectionVisibleMonths = 6
        projectionScrollDate = now
    }

    private func clampedProjectionStart(_ candidate: Date, visibleMonths: Int) -> Date {
        let latest = calendar.date(byAdding: .month, value: -visibleMonths, to: projectionEnd) ?? now
        return min(max(candidate, now), latest)
    }

    private func projectionDomain(_ points: [ProjectionPoint]) -> ClosedRange<Double> {
        let values = points.map(\.balance)
        let lower = values.min() ?? 0
        let upper = values.max() ?? 1
        let reference = max(abs(lower), abs(upper), 1)
        let span = max(upper - lower, reference * 0.10)
        let lowerPadding = max(span * 0.16, reference * 0.025)
        let upperPadding = max(span * 0.30, reference * 0.04)
        return (lower - lowerPadding)...(upper + upperPadding)
    }

    private func chartScheduledOccurrences(from startDate: Date, through endDate: Date) -> [ScheduledOccurrence] {
        let occurrences = FinancialEngine.scheduledOccurrences(
            for: store.snapshot,
            after: startDate.addingTimeInterval(-0.001),
            through: endDate,
            calendar: calendar
        )
        return Dictionary(grouping: occurrences, by: { $0.transaction.id }).values.flatMap { group in
            let sorted = group.sorted { $0.date < $1.date }
            let stride = max(1, Int(ceil(Double(sorted.count) / 12)))
            return sorted.enumerated().compactMap { index, occurrence in
                index.isMultiple(of: stride) || index == sorted.count - 1 ? occurrence : nil
            }
        }
        .sorted { $0.date < $1.date }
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
                HStack(spacing: 6) {
                    Text(transaction.category)
                        .font(.subheadline.weight(.medium))
                    if transaction.isScheduled {
                        Text(
                            transaction.scheduleRecurrence == .once
                                ? (transaction.date > Date() ? "待发生" : "已执行")
                                : "周期预约"
                        )
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(Color.signalBlue)
                    }
                }
                Text(transactionDetail)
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

    private var transactionDetail: String {
        if transaction.isScheduled {
            let nextDate = FinancialEngine.nextScheduledOccurrence(for: transaction, after: Date())?.date
                ?? transaction.date
            let schedule = FinancialEngine.scheduleTitle(for: transaction)
            let detail = "\(schedule) · 下次 \(AppFormat.shortDate.string(from: nextDate))"
            return transaction.note.isEmpty ? detail : "\(detail) · \(transaction.note)"
        }
        return transaction.note.isEmpty ? AppFormat.shortDate.string(from: transaction.date) : transaction.note
    }
}
