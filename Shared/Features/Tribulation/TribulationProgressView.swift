import SwiftUI

/// 雷劫进度展示（自动判定结果由 Coordinator 触发动画）。
public struct TribulationProgressView: View {
    let challenge: TribulationChallenge
    let evaluation: TribulationEvaluation?
    let isLockedOut: Bool
    let lockoutDaysRemaining: Int?
    let isEvaluating: Bool
    let onEvaluate: () -> Void

    private var realm: MajorRealm { MajorRealm.clampedMajor(challenge.tier) }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "cloud.bolt.fill")
                    .foregroundStyle(realm.primary)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        Text(challenge.name)
                            .cultivationDisplayFont(.headline, weight: .semibold)
                        difficultyStars
                    }
                    Text(challenge.subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            if isLockedOut, let days = lockoutDaysRemaining {
                Text("心魔未消，\(days) 日后方可再渡雷劫。")
                    .font(.caption)
                    .foregroundStyle(.orange)
            } else if let eval = evaluation, eval.challenge.tier == challenge.tier {
                ProgressView(value: eval.progress)
                    .progressViewStyle(.linear)
                    .accessibilityLabel("雷劫进度")
                    .tint(realm.primary)
                Text(String(format: "劫数进度 %.0f%%", eval.progress * 100))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                ForEach(eval.detailLines.indices, id: \.self) { index in
                    Text(eval.detailLines[index])
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if eval.isFulfilled {
                    Label("条件已圆满，雷劫可破！", systemImage: "checkmark.seal.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(realm.primary)
                } else if eval.didTimeOut {
                    Text("劫期已过而未成，将记为渡劫失败。")
                        .font(.caption2)
                        .foregroundStyle(.orange)
                }
            }

            if !isLockedOut {
                Button {
                    onEvaluate()
                } label: {
                    if isEvaluating {
                        ProgressView()
                            .tint(CultivationChrome.solidLabel)
                            .frame(maxWidth: .infinity)
                    } else {
                        Label {
                            Text("感应雷劫")
                        } icon: {
                            Image(systemName: "cloud.bolt.fill")
                                .foregroundStyle(CultivationChrome.gold)
                        }
                    }
                }
                .buttonStyle(CultivationPrimaryButtonStyle(accent: realm.primary, compact: true))
                .disabled(isEvaluating)
            }
        }
        .cultivationInsetCard()
    }

    private var difficultyStars: some View {
        Label("\(challenge.difficultyStars)", systemImage: "star.fill")
            .font(.caption2)
            .foregroundStyle(realm.secondary)
            .accessibilityLabel("难度 \(challenge.difficultyStars) 星")
    }
}
