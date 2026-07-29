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
                if adventure.inviteVisible {
                    Button("收起") { adventure.dismissInvite() }
                        .font(.caption)
                }
            }

            if let quest = adventure.currentQuest {
                Text(quest.title)
                    .font(.headline)
                Text(quest.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                ProgressView(value: quest.progress)
                    .tint(tint)

                HStack {
                    Text(quest.isComplete ? "条件已圆满" : String(format: "进度 %.0f%%", quest.progress * 100))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                    Spacer()
                    if quest.rewardClaimed {
                        Text("奖励已领")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    } else if quest.isComplete {
                        Text("灵力 +80")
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
        .accessibilityElement(children: .combine)
        .accessibilityLabel("本周奇遇")
    }
}
