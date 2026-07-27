import SwiftUI

enum TutorialStep: Int, CaseIterable, Identifiable {
    case liveBalance
    case monthOutlook
    case financeSettings
    case instantEntry
    case scheduledEntry
    case forecast
    case ledger
    case dataPrivacy

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .liveBalance: "从实时净资产开始"
        case .monthOutlook: "看清未来 30 天"
        case .financeSettings: "填写收支与资产负债"
        case .instantEntry: "发生后，立即记一笔"
        case .scheduledEntry: "发生前，先预约"
        case .forecast: "拖动时间，观察决定"
        case .ledger: "每一笔都有清楚去向"
        case .dataPrivacy: "示例与你的数据完全独立"
        }
    }

    var detail: String {
        switch self {
        case .liveBalance:
            "这里专注展示持续结算后的实时净资产；存款与负债只用于在财务设置中建立当前快照。当前看到的全部是教程示例。"
        case .monthOutlook:
            "月底余额与滚动 30 天净变化会综合月度计划、预约流水、历史规律和投资收益，不会因月底临近而机械缩小。"
        case .financeSettings:
            "在财务设置中分别填写月度收入、月度支出、总存款、总负债和投资年化收益；净资产始终等于总存款减总负债。"
        case .instantEntry:
            "已经发生的收入或支出直接记入当前时间，余额、台账和预测会立即同步校正。"
        case .scheduledEntry:
            "未来的大额计划可预约一次；房租、工资或通勤可设置每天、每周多选星期、每月或每年重复。"
        case .forecast:
            "预测图可拖动、放大和缩小，最长查看未来 30 年。示例中的旅行、房租和奖金会在发生日改变曲线。"
        case .ledger:
            "台账区分已入账与待发生，支持搜索、筛选和删除；重复的咖啡等流水还会被识别为后续预测规律。"
        case .dataPrivacy:
            "教程从不写入账本或桌面小组件。结束后会恢复你原来的数据，首次使用则回到干净账本；以后可随时点击“教程”重看。"
        }
    }

    var showsLedger: Bool { self == .ledger }
}

struct TutorialCoachmark: View {
    let step: TutorialStep
    let onPrevious: () -> Void
    let onNext: () -> Void
    let onExit: () -> Void

    private var index: Int { step.rawValue + 1 }
    private var isLast: Bool { step == TutorialStep.allCases.last }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("教程示例数据", systemImage: "sparkles")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.signalBlue)
                Spacer()
                Text("\(index) / \(TutorialStep.allCases.count)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 7) {
                Text(step.title)
                    .font(.title3.weight(.semibold))
                Text(step.detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 7) {
                ForEach(TutorialStep.allCases) { item in
                    Capsule()
                        .fill(item.rawValue <= step.rawValue ? Color.signalBlue : Color.secondary.opacity(0.20))
                        .frame(maxWidth: .infinity)
                        .frame(height: 3)
                }
            }

            HStack {
                Button("退出教程", action: onExit)
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                Spacer()
                Button(action: onPrevious) {
                    Label("上一步", systemImage: "chevron.left")
                }
                .disabled(step == TutorialStep.allCases.first)
                Button(action: onNext) {
                    Label(isLast ? "开始使用" : "下一步", systemImage: isLast ? "checkmark" : "chevron.right")
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(18)
        .frame(width: 390)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Color.signalBlue.opacity(0.32), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.18), radius: 22, y: 10)
        .accessibilityAddTraits(.isModal)
    }
}

private struct TutorialHighlightModifier: ViewModifier {
    let active: Bool

    func body(content: Content) -> some View {
        content
            .overlay {
                if active {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(Color.signalBlue, lineWidth: 3)
                        .padding(-5)
                        .shadow(color: Color.signalBlue.opacity(0.45), radius: 8)
                        .allowsHitTesting(false)
                }
            }
            .zIndex(active ? 20 : 0)
            .animation(.easeInOut(duration: 0.18), value: active)
    }
}

extension View {
    func tutorialHighlight(_ active: Bool) -> some View {
        modifier(TutorialHighlightModifier(active: active))
    }
}
