import Combine
import SwiftUI

enum SidebarItem: String, CaseIterable, Identifiable {
    case dashboard
    case ledger

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dashboard: "资产总览"
        case .ledger: "收支台账"
        }
    }

    var icon: String {
        switch self {
        case .dashboard: "chart.xyaxis.line"
        case .ledger: "list.bullet.rectangle"
        }
    }
}

struct ContentView: View {
    @EnvironmentObject private var store: FinanceStore
    @State private var selection: SidebarItem? = .dashboard
    @State private var now = Date()
    @State private var showingAddTransaction = false
    @State private var showingScheduledTransaction = false
    @State private var showingSettings = false

    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        NavigationSplitView {
            List(SidebarItem.allCases, selection: $selection) { item in
                Label(item.title, systemImage: item.icon)
                    .tag(item)
            }
            .navigationTitle("资产脉搏")
            .safeAreaInset(edge: .bottom) {
                sidebarStatus
            }
        } detail: {
            switch selection ?? .dashboard {
            case .dashboard:
                DashboardView(
                    now: now,
                    onAddTransaction: { showingAddTransaction = true },
                    onOpenSettings: { showingSettings = true }
                )
            case .ledger:
                LedgerView(now: now)
            }
        }
        .toolbar {
            ToolbarItemGroup {
                Button {
                    showingAddTransaction = true
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "plus")
                        Text("记一笔")
                    }
                }
                .help("追加一笔收支")

                Button {
                    showingScheduledTransaction = true
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "calendar.badge.plus")
                        Text("预约入账")
                    }
                }
                .help("创建单次或周期预约")

                Button {
                    showingSettings = true
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "slider.horizontal.3")
                        Text("月度设置")
                    }
                }
                .help("月度财务设置")
            }
        }
        .sheet(isPresented: $showingAddTransaction) {
            AddTransactionView()
                .environmentObject(store)
        }
        .sheet(isPresented: $showingScheduledTransaction) {
            ScheduledTransactionView()
                .environmentObject(store)
        }
        .sheet(isPresented: $showingSettings) {
            FinanceSettingsView(
                initialIncome: store.snapshot.monthlyIncome,
                initialExpense: store.snapshot.monthlyExpense,
                initialAnnualReturnRate: store.snapshot.annualReturnRate,
                initialBalance: store.balance(at: now),
                initialCurrency: store.snapshot.currencyCode
            )
            .environmentObject(store)
        }
        .alert(
            "本地数据错误",
            isPresented: Binding(
                get: { store.persistenceError != nil },
                set: { if !$0 { store.dismissPersistenceError() } }
            )
        ) {
            Button("好") { store.dismissPersistenceError() }
        } message: {
            Text(store.persistenceError ?? "未知错误")
        }
        .onReceive(timer) { now = $0 }
    }

    private var sidebarStatus: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(Color.assetGreen)
                .frame(width: 7, height: 7)
            VStack(alignment: .leading, spacing: 2) {
                Text("实时计算中")
                    .font(.caption.weight(.medium))
                Text(now, style: .time)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }
}
