import Combine
import SwiftUI

/// 洞府入场微仪式：完整入场 ≤1s 可点；短时回访淡入；减弱动态效果仅 opacity。
@MainActor
public final class CultivationEntranceController: ObservableObject {
    public enum Mode: Equatable {
        case full
        case brief
        case instant
    }

    @Published public private(set) var mode: Mode = .instant
    @Published public private(set) var sealReady = false
    @Published public private(set) var titleReady = false
    @Published public private(set) var contentReady = false
    @Published public private(set) var allowsInteraction = false

    private var playedThisActivation = false

    public init() {}

    public var isUITestOrPreview: Bool {
        let env = ProcessInfo.processInfo.environment
        if env["XCODE_RUNNING_FOR_PREVIEWS"] == "1" { return true }
        if env["PACETRANSCEND_DISABLE_ENTRANCE"] == "1" { return true }
        return false
    }

    public func playIfNeeded(reduceMotion: Bool, forceBrief: Bool = false) {
        guard !playedThisActivation else { return }
        playedThisActivation = true

        if isUITestOrPreview {
            snapInstant()
            return
        }

        let full = !forceBrief && CultivationOnboardingFlags.shouldPlayFullEntrance()
        if reduceMotion {
            mode = full ? .full : .brief
            playReduceMotion(full: full)
            return
        }

        if full {
            mode = .full
            CultivationOnboardingFlags.recordFullEntrance()
            playFull()
        } else {
            mode = .brief
            playBrief()
        }
    }

    public func noteBackground() {
        playedThisActivation = false
    }

    private func snapInstant() {
        mode = .instant
        sealReady = true
        titleReady = true
        contentReady = true
        allowsInteraction = true
    }

    private func playReduceMotion(full: Bool) {
        sealReady = false
        titleReady = false
        contentReady = false
        allowsInteraction = false
        let fade: Double = full ? 0.35 : 0.2
        withAnimation(.easeOut(duration: fade)) {
            sealReady = true
            titleReady = true
            contentReady = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + fade) {
            self.allowsInteraction = true
        }
        if full { CultivationOnboardingFlags.recordFullEntrance() }
    }

    private func playFull() {
        sealReady = false
        titleReady = false
        contentReady = false
        allowsInteraction = false

        // 0–180ms：内容透明
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
            withAnimation(.easeOut(duration: 0.34)) {
                self.sealReady = true
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.40) {
            withAnimation(.easeOut(duration: 0.30)) {
                self.titleReady = true
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.60) {
            withAnimation(.easeOut(duration: 0.30)) {
                self.contentReady = true
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.90) {
            self.allowsInteraction = true
        }
    }

    private func playBrief() {
        sealReady = false
        titleReady = false
        contentReady = false
        allowsInteraction = false
        withAnimation(.easeOut(duration: 0.2)) {
            sealReady = true
            titleReady = true
            contentReady = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            self.allowsInteraction = true
        }
    }
}

public struct CultivationEntranceSealModifier: ViewModifier {
    @ObservedObject var entrance: CultivationEntranceController
    var reduceMotion: Bool

    public func body(content: Content) -> some View {
        content
            .opacity(entrance.sealReady ? 1 : 0)
            .scaleEffect(sealScale)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.34), value: entrance.sealReady)
    }

    private var sealScale: CGFloat {
        if reduceMotion { return 1 }
        return entrance.sealReady ? 1.0 : 0.92
    }
}

public struct CultivationEntranceTitleModifier: ViewModifier {
    @ObservedObject var entrance: CultivationEntranceController
    var reduceMotion: Bool

    public func body(content: Content) -> some View {
        content
            .opacity(entrance.titleReady ? 1 : 0)
            .offset(y: titleOffset)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.30), value: entrance.titleReady)
    }

    private var titleOffset: CGFloat {
        if reduceMotion { return 0 }
        return entrance.titleReady ? 0 : 12
    }
}

public struct CultivationEntranceContentModifier: ViewModifier {
    @ObservedObject var entrance: CultivationEntranceController

    public func body(content: Content) -> some View {
        content
            .opacity(entrance.contentReady ? 1 : 0)
    }
}

public extension View {
    func cultivationEntranceSeal(_ entrance: CultivationEntranceController, reduceMotion: Bool) -> some View {
        modifier(CultivationEntranceSealModifier(entrance: entrance, reduceMotion: reduceMotion))
    }

    func cultivationEntranceTitle(_ entrance: CultivationEntranceController, reduceMotion: Bool) -> some View {
        modifier(CultivationEntranceTitleModifier(entrance: entrance, reduceMotion: reduceMotion))
    }

    func cultivationEntranceContent(_ entrance: CultivationEntranceController) -> some View {
        modifier(CultivationEntranceContentModifier(entrance: entrance))
    }
}
