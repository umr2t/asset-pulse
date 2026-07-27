import SwiftUI

enum LedgerFilter: String, CaseIterable, Identifiable {
    case all
    case income
    case expense

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: "全部"
        case .income: "收入"
        case .expense: "支出"
        }
    }
}

struct LedgerView: View {
    @EnvironmentObject private var store: FinanceStore
    let now: Date
    let tutorialStep: TutorialStep?

    @State private var filter: LedgerFilter = .all
    @State private var searchText = ""
    @State private var selection = Set<UUID>()
    @State private var editingTransaction: LedgerTransaction?

    private var filteredTransactions: [LedgerTransaction] {
        store.snapshot.transactions.filter { transaction in
            let kindMatches = filter == .all || transaction.kind.rawValue == filter.rawValue
            let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            let searchMatches = query.isEmpty
                || transaction.category.localizedCaseInsensitiveContains(query)
                || transaction.note.localizedCaseInsensitiveContains(query)
                || FinancialEngine.scheduleTitle(for: transaction).localizedCaseInsensitiveContains(query)
            return kindMatches && searchMatches
        }
    }

    private var summary: MonthlyLedgerSummary {
        store.ledgerSummary(containing: now)
    }

    private var currency: String { store.snapshot.currencyCode }
    private var patternCount: Int {
        FinancialEngine.recurringLedgerPatterns(for: store.snapshot, at: now).count
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            summaryStrip
            Divider()
            table
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .navigationTitle("收支台账")
        .searchable(text: $searchText, placement: .toolbar, prompt: "搜索分类或备注")
        .onDeleteCommand(perform: deleteSelection)
        .sheet(item: $editingTransaction) { transaction in
            EditTransactionView(transaction: transaction, referenceDate: now)
                .environmentObject(store)
        }
    }

    private var header: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("收支台账")
                    .font(.system(size: 26, weight: .semibold))
                Text("共 \(store.snapshot.transactions.count) 笔记录 · 已识别 \(patternCount) 项预测规律")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Picker("筛选", selection: $filter) {
                ForEach(LedgerFilter.allCases) { item in
                    Text(item.title).tag(item)
                }
            }
            .labelsHidden()
            .pickerStyle(.segmented)
            .frame(width: 240)

            Button(action: editSelection) {
                Image(systemName: "pencil")
            }
            .disabled(selectedTransaction == nil)
            .help("编辑选中的流水")

            Button(role: .destructive, action: deleteSelection) {
                Image(systemName: "trash")
            }
            .disabled(selection.isEmpty)
            .help("删除选中的流水")
        }
        .padding(24)
    }

    private var summaryStrip: some View {
        HStack(spacing: 0) {
            LedgerSummaryCell(
                title: "本月单笔收入合计",
                value: AppFormat.currency(summary.income, code: currency),
                color: .assetGreen
            )
            Divider().frame(height: 40)
            LedgerSummaryCell(
                title: "本月单笔支出合计",
                value: AppFormat.currency(summary.expense, code: currency),
                color: .expenseCoral
            )
            Divider().frame(height: 40)
            LedgerSummaryCell(
                title: "本月单笔净额",
                value: AppFormat.currency(summary.net, code: currency, signed: true),
                color: summary.net >= 0 ? .signalBlue : .expenseCoral
            )
        }
        .padding(.vertical, 12)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.55))
    }

    private var table: some View {
        Table(filteredTransactions, selection: $selection) {
            TableColumn("发生 / 下次") { transaction in
                let displayDate = transaction.isScheduled
                    ? FinancialEngine.nextScheduledOccurrence(for: transaction, after: now)?.date ?? transaction.date
                    : transaction.date
                Text(displayDate, format: .dateTime.year().month().day())
                    .foregroundStyle(transaction.isScheduled ? Color.signalBlue : Color.secondary)
            }
            .width(min: 110, ideal: 130)

            TableColumn("状态 / 周期") { transaction in
                let isPending = transaction.isScheduled
                    && (transaction.scheduleRecurrence != .once || transaction.date > now)
                let title = transaction.isScheduled
                    ? (transaction.scheduleRecurrence == .once
                        ? (transaction.date > now ? "待发生" : "已执行")
                        : FinancialEngine.scheduleTitle(for: transaction))
                    : "已入账"
                Label(
                    title,
                    systemImage: transaction.scheduleRecurrence == .once
                        ? (isPending ? "calendar.badge.clock" : "checkmark.circle")
                        : "repeat"
                )
                .font(.caption.weight(.medium))
                .foregroundStyle(isPending ? Color.signalBlue : Color.secondary)
            }
            .width(min: 105, ideal: 135)

            TableColumn("类型") { transaction in
                Label(transaction.kind.title, systemImage: transaction.kind.icon)
                    .foregroundStyle(transaction.kind == .income ? Color.assetGreen : Color.expenseCoral)
            }
            .width(min: 80, ideal: 90)

            TableColumn("分类") { transaction in
                Text(transaction.category)
                    .fontWeight(.medium)
            }
            .width(min: 100, ideal: 130)

            TableColumn("备注") { transaction in
                Text(transaction.note.isEmpty ? "-" : transaction.note)
                    .foregroundStyle(transaction.note.isEmpty ? Color.secondary : Color.primary)
                    .lineLimit(1)
            }
            .width(min: 180, ideal: 320)

            TableColumn("金额") { transaction in
                Text(AppFormat.currency(transaction.signedAmount, code: currency, signed: true))
                    .font(.body.monospacedDigit().weight(.semibold))
                    .foregroundStyle(transaction.kind == .income ? Color.assetGreen : Color.expenseCoral)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .width(min: 130, ideal: 160)
        }
        .tutorialHighlight(tutorialStep == .ledger)
        .overlay {
            if filteredTransactions.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: searchText.isEmpty ? "list.bullet.rectangle" : "magnifyingglass")
                        .font(.system(size: 28))
                        .foregroundStyle(.tertiary)
                    Text(searchText.isEmpty ? "暂无流水" : "没有匹配的流水")
                        .font(.headline)
                    Text(searchText.isEmpty ? "点击工具栏加号记入第一笔收支" : "尝试更换筛选条件或关键词")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .contextMenu(forSelectionType: UUID.self) { items in
            if items.count == 1 {
                Button {
                    edit(items)
                } label: {
                    Label("编辑流水", systemImage: "pencil")
                }
            }
            Button(role: .destructive) {
                delete(items)
            } label: {
                Label("删除流水", systemImage: "trash")
            }
            .disabled(items.isEmpty)
        } primaryAction: { items in
            edit(items)
        }
    }

    private func deleteSelection() {
        delete(selection)
    }

    private var selectedTransaction: LedgerTransaction? {
        guard selection.count == 1, let id = selection.first else { return nil }
        return store.snapshot.transactions.first { $0.id == id }
    }

    private func editSelection() {
        edit(selection)
    }

    private func edit(_ items: Set<UUID>) {
        guard items.count == 1, let id = items.first else { return }
        editingTransaction = store.snapshot.transactions.first { $0.id == id }
    }

    private func delete(_ items: Set<UUID>) {
        store.deleteTransactions(ids: items, at: now)
        selection.subtract(items)
    }
}

private struct LedgerSummaryCell: View {
    let title: String
    let value: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title3.monospacedDigit().weight(.semibold))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 24)
    }
}
