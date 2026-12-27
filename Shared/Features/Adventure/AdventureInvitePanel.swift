import SwiftUI

/// 奇遇邀请与本周任务进度面板。
public struct AdventureInvitePanel: View {
    @EnvironmentObject private var store: CultivationLocalStore
    @ObservedObject var adventure: AdventureCoordinator
    let tint: Color

    public init(adventure: AdventureCoordinator, tint: Color) {
        self.adventure = adventure
        self.tint = tint
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("本周奇遇", systemImage: "sparkles")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                if adventure.inviteVisible {
                    Button("已阅") { adventure.dismissInvite() }
                        .font(.caption)
                }
            }

            if let quest = adventure.currentQuest {
                let claimed = quest.rewardClaimed || store.rewards.adventureWeek == quest.weekKey
                Text(quest.goal.title)
                    .font(.headline)
                Text(quest.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                ProgressView(value: claimed ? 1 : quest.progress)
                    .tint(tint)

                HStack {
                    Text(claimed || quest.isComplete ? "条件已圆满" : String(format: "进度 %.0f%%", quest.progress * 100))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                    Spacer()
                    if claimed {
                        Text("奖励已领").font(.caption)
                    } else if !store.isAtSummit {
                        let reward = CultivationSpiritFormulas.adventureRewardSpirit(majorLevel: store.major, minorLevel: store.minor)
                        Text("预计 +\(Int(reward)) 灵力")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(tint)
                    }
                }
            }

            if let msg = adventure.lastMessage {
                Text(msg)
                    .font(.caption2)
                    .foregroundStyle(tint)
            }
        }
        .cultivationInsetCard()
        .accessibilityElement(children: .contain)
    }
}

/// 每日灵阵不依赖 HealthKit，未授权也可完整游玩。
struct DailySealPanel: View {
    @EnvironmentObject private var store: CultivationLocalStore
    @Environment(\.scenePhase) private var phase
    @State private var puzzle = DailySealPuzzle(day: CultivationPersistence.dayKey())
    @State private var expanded = false
    @State private var path: [DailySealPuzzle.Seal] = []

    private var day: String { puzzle.day }
    private var solved: Bool { store.rewards.sealDay == day }

    private var summary: String {
        if solved {
            let amount = Int(store.rewards.sealAmount ?? 0)
            return amount > 0 ? "阵成 · 灵力 +\(amount)" : "阵成 · 功德圆满"
        }
        if store.isAtSummit { return "三印破阵" }
        return "破阵 +\(Int(DailySealPuzzle.reward(need: store.expRequiredNow()))) 灵力"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                refreshDay()
                expanded.toggle()
            } label: {
                HStack {
                    Image(systemName: solved ? "checkmark.seal.fill" : "seal")
                        .foregroundStyle(CultivationChrome.gold)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("每日灵阵").cultivationDisplayFont(.headline, weight: .semibold)
                        Text(summary).font(.caption).foregroundStyle(CultivationChrome.mentalBoost)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: expanded ? "chevron.up" : "chevron.down").font(.caption)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(expanded ? "已展开" : "已折叠")
            if expanded {
                Divider()
                if solved {
                    Text("今日阵眼已开，明日再来。").font(.caption)
                } else {
                    board
                }
            }
        }
        .cultivationInsetCard()
        .onChange(of: phase) { _, next in
            if next == .active { refreshDay() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in refreshDay() }
    }

    private var board: some View {
        let current = puzzle.value(path) ?? puzzle.start
        return VStack(alignment: .leading, spacing: 10) {
            Text("从 \(puzzle.start) 起，依次施三印，恰好达到 \(puzzle.target)。每印限用一次，灵气不可为负。")
                .font(.caption)
                .foregroundStyle(.secondary)
            Text("灵气 \(current)  →  \(puzzle.target)")
                .font(.headline.monospacedDigit())
                .foregroundStyle(CultivationChrome.gold)
                .accessibilityLabel("当前灵气 \(current)，目标 \(puzzle.target)")
            Text(path.isEmpty ? "待施印 · 0 / 3" : path.map(symbol).joined(separator: "  →  "))
                .font(.subheadline.monospacedDigit())
            if path.count == 3 {
                Text("相差 \(abs(puzzle.target - current)) 点，试试换个顺序。")
                    .font(.caption)
                    .foregroundStyle(CultivationChrome.mentalBoost)
            } else {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                    ForEach(DailySealPuzzle.Seal.allCases, id: \.self) { seal in
                        let enabled = puzzle.value(path + [seal]) != nil
                        Button {
                            guard day == CultivationPersistence.dayKey() else { refreshDay(); return }
                            let next = path + [seal]
                            guard puzzle.value(next) != nil else { return }
                            path = next
                            if puzzle.solves(next) { store.solveSeal(day: day, path: next) }
                        } label: {
                            VStack(spacing: 3) {
                                Text(name(seal))
                                    .cultivationDisplayFont(.caption, weight: .medium)
                                    .foregroundStyle(CultivationChrome.gold)
                                Text(symbol(seal)).font(.headline.monospacedDigit())
                            }
                                .padding(.vertical, 6)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .background(CultivationChrome.jadeFill, in: RoundedRectangle(cornerRadius: 10))
                                .overlay(RoundedRectangle(cornerRadius: 10).stroke(CultivationChrome.goldSoft))
                        }
                        .buttonStyle(.plain)
                        .disabled(!enabled)
                        .opacity(enabled ? 1 : 0.35)
                        .accessibilityLabel("\(name(seal))，\(spoken(seal))")
                    }
                }
            }
            if !path.isEmpty {
                HStack {
                    Button("撤印") { if !path.isEmpty { path.removeLast() } }
                    Spacer()
                    Button("重来") { path = [] }
                }
                .font(.subheadline)
                .buttonStyle(.bordered)
            }
        }
    }

    private func refreshDay() {
        let today = CultivationPersistence.dayKey()
        if today != day { puzzle = DailySealPuzzle(day: today); path = [] }
    }

    private func name(_ seal: DailySealPuzzle.Seal) -> String {
        switch seal {
        case .spring: "聚气"
        case .eclipse: "散灵"
        case .twins: "两仪"
        case .trinity: "三才"
        }
    }

    private func symbol(_ seal: DailySealPuzzle.Seal) -> String {
        switch seal {
        case .spring: "+\(puzzle.addition)"
        case .eclipse: "−\(puzzle.subtraction)"
        case .twins: "×2"
        case .trinity: "×3"
        }
    }

    private func spoken(_ seal: DailySealPuzzle.Seal) -> String {
        switch seal {
        case .spring: "加 \(puzzle.addition)"
        case .eclipse: "减 \(puzzle.subtraction)"
        case .twins: "乘二"
        case .trinity: "乘三"
        }
    }
}
