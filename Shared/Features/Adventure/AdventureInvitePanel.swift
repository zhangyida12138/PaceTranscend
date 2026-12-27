import SwiftUI

/// 奇遇邀请与本周任务进度面板。
public struct AdventureInvitePanel: View {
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
                if adventure.currentQuest?.rewardClaimed == true {
                    Label("已领奖", systemImage: "checkmark.circle.fill").font(.caption).foregroundStyle(tint)
                }
            }

            if let quest = adventure.currentQuest {
                Text(quest.goal.title)
                    .font(.headline)
                Text(quest.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                ProgressView(value: quest.progress)
                    .tint(tint)

                if !quest.rewardClaimed {
                    Text(quest.isComplete ? "正在结算" : String(format: "进度 %.0f%% · 每周可领取一次", quest.progress * 100))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }

            if let msg = adventure.lastMessage {
                Text(msg)
                    .font(.caption2)
                    .foregroundStyle(tint)
            }
        }
        .cultivationInsetCard()
        .accessibilityElement(children: .combine)
    }
}
