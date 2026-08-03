import SwiftUI

/// 双端同步状态条：始终可见，便于真机排查配对/伴侣/可达问题。
public struct CultivationSyncStatusBanner: View {
    @ObservedObject private var companion = CultivationCompanionSync.shared
    var compact: Bool = false

    public init(compact: Bool = false) {
        self.compact = compact
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: compact ? 4 : 6) {
            HStack(spacing: 6) {
                Circle()
                    .fill(companion.companionLinkHealthy ? CultivationChrome.mentalBoost : Color.orange)
                    .frame(width: 6, height: 6)
                Text(companion.companionLinkHealthy ? "双端已连通" : "双端未连通")
                    .font(compact ? .caption2.weight(.semibold) : .caption.weight(.semibold))
                    .foregroundStyle(CultivationChrome.solidLabel.opacity(0.92))
                Spacer(minLength: 0)
                Button("同步") {
                    Task { await CultivationCompanionSync.shared.reconcileWithCompanion() }
                }
                .font(.caption2.weight(.semibold))
                .foregroundStyle(CultivationChrome.gold)
                .buttonStyle(.plain)
            }
            Text(companion.diagnosticLine)
                .font(.system(size: compact ? 9 : 11, weight: .regular, design: .monospaced))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, compact ? 8 : 12)
        .padding(.vertical, compact ? 6 : 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: compact ? 8 : 10, style: .continuous)
                .fill(CultivationChrome.ink.opacity(0.72))
                .overlay {
                    RoundedRectangle(cornerRadius: compact ? 8 : 10, style: .continuous)
                        .strokeBorder(
                            companion.companionLinkHealthy
                                ? CultivationChrome.mentalBoost.opacity(0.45)
                                : Color.orange.opacity(0.45),
                            lineWidth: 1
                        )
                }
        }
        .environment(\.colorScheme, .dark)
    }
}
