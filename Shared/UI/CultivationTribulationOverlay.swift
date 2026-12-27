import SwiftUI

/// iPhone / Watch 共用的雷劫结果弹层与自动触发绑定。
public struct CultivationTribulationOverlayModifier: ViewModifier {
    @ObservedObject var sync: CultivationSyncCoordinator
    @ObservedObject var store: CultivationLocalStore
    @Binding var isPresented: Bool
    @Binding var outcome: TribulationOutcome

    public func body(content: Content) -> some View {
        content
            .onChange(of: sync.pendingTribulationOutcome, initial: true) { _, pending in
                guard let pending else { return }
                outcome = pending
                isPresented = true
            }
            .overlay {
                if isPresented {
                    TribulationOutcomeOverlay(
                        outcome: outcome,
                        breakingFromMajor: sync.outcomeLevel ?? store.major,
                        isPresented: $isPresented,
                        onFinished: {
                            #if DEBUG
                            if sync.outcomeLevel == nil, outcome == .success { store.resolveTribulationSuccess() }
                            #endif
                            sync.clearPendingTribulationOutcome()
                        }
                    )
                }
            }
    }
}

extension View {
    public func cultivationTribulationOverlay(
        sync: CultivationSyncCoordinator,
        store: CultivationLocalStore,
        isPresented: Binding<Bool>,
        outcome: Binding<TribulationOutcome>
    ) -> some View {
        modifier(CultivationTribulationOverlayModifier(
            sync: sync,
            store: store,
            isPresented: isPresented,
            outcome: outcome
        ))
    }
}
