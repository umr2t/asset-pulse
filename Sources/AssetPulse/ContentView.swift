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
    @AppStorage("assetPulse.tutorial.completed.v1") private var tutorialCompleted = false
    @State private var selection: SidebarItem? = .dashboard
    @State private var now = Date()
    @State private var showingAddTransaction = false
    @State private var showingScheduledTransaction = false
    @State private var showingSettings = false
    @State private var tutorialStep: TutorialStep?
    @State private var checkedInitialTutorial = false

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
                    tutorialStep: tutorialStep,
                    onAddTransaction: { openAddTransaction() },
                    onOpenSettings: { openSettings() }
                )
            case .ledger:
                LedgerView(now: now, tutorialStep: tutorialStep)
            }
        }
        .toolbar {
            ToolbarItemGroup {
                Button {
                    openAddTransaction()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "plus")
                        Text("记一笔")
                    }
                }
                .help("追加一笔收支")
                .tutorialHighlight(tutorialStep == .instantEntry)

                Button {
                    openScheduledTransaction()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "calendar.badge.plus")
                        Text("预约入账")
                    }
                }
                .help("创建单次或周期预约")
                .tutorialHighlight(tutorialStep == .scheduledEntry)

                Button {
                    openSettings()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "slider.horizontal.3")
                        Text("财务设置")
                    }
                }
                .help("设置收支、存款、负债与预测参数")
                .tutorialHighlight(tutorialStep == .financeSettings)

                Button {
                    beginTutorial()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "questionmark.circle")
                        Text("教程")
                    }
                }
                .help("查看功能教程")
                .tutorialHighlight(tutorialStep == .dataPrivacy)
            }
        }
        .overlay(alignment: .bottomTrailing) {
            if let tutorialStep {
                TutorialCoachmark(
                    step: tutorialStep,
                    onPrevious: previousTutorialStep,
                    onNext: nextTutorialStep,
                    onExit: finishTutorial
                )
                .padding(24)
                .transition(.move(edge: .trailing).combined(with: .opacity))
                .zIndex(100)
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
                initialSavings: store.position(at: now).savings,
                initialDebt: store.position(at: now).debt,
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
        .onAppear {
            guard !checkedInitialTutorial else { return }
            checkedInitialTutorial = true
            let environment = ProcessInfo.processInfo.environment
            if environment["ASSET_PULSE_FORCE_TUTORIAL"] == "1"
                || (!tutorialCompleted && environment["ASSET_PULSE_SKIP_TUTORIAL"] != "1") {
                beginTutorial()
            }
        }
        .onChange(of: tutorialStep) { _, step in
            withAnimation(.easeInOut(duration: 0.18)) {
                selection = step?.showsLedger == true ? .ledger : .dashboard
            }
        }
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

    private func openAddTransaction() {
        guard tutorialStep == nil else { return }
        showingAddTransaction = true
    }

    private func openScheduledTransaction() {
        guard tutorialStep == nil else { return }
        showingScheduledTransaction = true
    }

    private func openSettings() {
        guard tutorialStep == nil else { return }
        showingSettings = true
    }

    private func beginTutorial() {
        showingAddTransaction = false
        showingScheduledTransaction = false
        showingSettings = false
        store.beginTutorial(at: now)
        selection = .dashboard
        withAnimation(.easeInOut(duration: 0.20)) {
            tutorialStep = .liveBalance
        }
    }

    private func previousTutorialStep() {
        guard let tutorialStep,
              TutorialStep.allCases.indices.contains(tutorialStep.rawValue - 1)
        else { return }
        self.tutorialStep = TutorialStep.allCases[tutorialStep.rawValue - 1]
    }

    private func nextTutorialStep() {
        guard let tutorialStep else { return }
        let nextIndex = tutorialStep.rawValue + 1
        guard TutorialStep.allCases.indices.contains(nextIndex) else {
            finishTutorial()
            return
        }
        self.tutorialStep = TutorialStep.allCases[nextIndex]
    }

    private func finishTutorial() {
        store.endTutorial()
        tutorialCompleted = true
        selection = .dashboard
        withAnimation(.easeInOut(duration: 0.18)) {
            tutorialStep = nil
        }
    }
}
