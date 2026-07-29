import SwiftUI

/// 雷劫结果：成功 / 失败；视觉随突破前的大境界（劫阶）变化。
public enum TribulationOutcome: Sendable {
    case success
    case failure
}

public struct TribulationOutcomeOverlay: View {
    let outcome: TribulationOutcome
    /// 正在突破的大境界（1…8）；飞升前最后一劫为 8。
    var breakingFromMajor: Int = 1
    @Binding var isPresented: Bool
    var onFinished: () -> Void = {}

    @State private var stage: Int = 0
    @State private var boltProgress: CGFloat = 0
    @State private var bloom: CGFloat = 0
    @State private var titleOpacity: Double = 0
    @State private var shake: CGFloat = 0

    private var style: TribulationVisualStyle {
        TribulationVisualStyle.style(forBreakingFrom: breakingFromMajor, outcome: outcome)
    }

    public init(
        outcome: TribulationOutcome,
        breakingFromMajor: Int = 1,
        isPresented: Binding<Bool>,
        onFinished: @escaping () -> Void = {}
    ) {
        self.outcome = outcome
        self.breakingFromMajor = max(1, min(8, breakingFromMajor))
        self._isPresented = isPresented
        self.onFinished = onFinished
    }

    public var body: some View {
        ZStack {
            backdrop
            ringAccent
            lightningLayer
            mistBurst
            titleLabel
        }
        .compositingGroup()
        .transition(.opacity.combined(with: .scale(0.98)))
        .onAppear { runSequence() }
        .offset(x: shake)
    }

    private var backdrop: some View {
        RadialGradient(
            colors: style.backdropColors,
            center: .center,
            startRadius: 30,
            endRadius: 420
        )
        .ignoresSafeArea()
        .opacity(stage >= 0 ? 1 : 0)
    }

    @ViewBuilder
    private var ringAccent: some View {
        if style.showOrbitRings {
            TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: false)) { timeline in
                let t = timeline.date.timeIntervalSinceReferenceDate
                ZStack {
                    ForEach(0..<style.orbitCount, id: \.self) { i in
                        Circle()
                            .stroke(
                                AngularGradient(
                                    colors: style.orbitColors,
                                    center: .center
                                ),
                                lineWidth: 2
                            )
                            .frame(width: 120 + CGFloat(i) * 36, height: 120 + CGFloat(i) * 36)
                            .rotationEffect(.degrees(t * style.orbitSpeed * (i % 2 == 0 ? 1 : -1) + Double(i) * 40))
                            .opacity(0.35 + bloom * 0.4)
                    }
                }
            }
            .opacity(stage >= 1 ? 1 : 0)
        }
    }

    private var lightningLayer: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: false)) { _ in
            Canvas { ctx, size in
                let center = CGPoint(x: size.width / 2, y: size.height * 0.38)
                let bolts = style.makeBolts(in: size, center: center)
                for bolt in bolts {
                    var path = bolt.path
                    path = path.trimmedPath(from: 0, to: boltProgress)
                    ctx.stroke(
                        path,
                        with: .color(bolt.color),
                        style: StrokeStyle(lineWidth: bolt.width, lineCap: .round, lineJoin: .round)
                    )
                }
            }
            .allowsHitTesting(false)
        }
        .opacity(stage >= 1 ? 1 : 0)
    }

    private var mistBurst: some View {
        Circle()
            .fill(
                RadialGradient(
                    colors: style.burstColors,
                    center: .center,
                    startRadius: 10,
                    endRadius: 260 * bloom
                )
            )
            .scaleEffect(0.2 + bloom * style.bloomScale)
            .blur(radius: style.bloomBlur)
            .opacity(stage >= 2 ? 0.95 : 0)
    }

    private var titleLabel: some View {
        VStack(spacing: 10) {
            Text(style.challengeName)
                .font(.caption.weight(.semibold))
                .foregroundStyle(style.accent.opacity(0.9))
            Text(outcome == .success ? style.successTitle : style.failureTitle)
                .font(.system(.title, design: .rounded))
                .fontWeight(.semibold)
                .foregroundStyle(
                    LinearGradient(
                        colors: style.titleGradient,
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .shadow(color: style.accent.opacity(0.4), radius: 12)
            Text(outcome == .success ? style.successSubtitle : style.failureSubtitle)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
        }
        .opacity(titleOpacity)
        .padding(.top, 120)
    }

    private func runSequence() {
        stage = 0
        boltProgress = 0
        bloom = 0
        titleOpacity = 0
        shake = 0

        withAnimation(XiuxianMotion.tribulationIntro) {
            stage = 1
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            withAnimation(.easeOut(duration: style.boltDuration)) {
                boltProgress = 1
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.48) {
            withAnimation(XiuxianMotion.tribulationPeak) {
                stage = 2
                bloom = 1
            }
            if outcome == .failure {
                withAnimation(.easeInOut(duration: 0.12).repeatCount(style.shakeCount, autoreverses: true)) {
                    shake = style.shakeAmount
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
                    shake = 0
                }
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.72) {
            withAnimation(XiuxianMotion.tribulationOutro) {
                titleOpacity = 1
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
            withAnimation(.easeInOut(duration: 0.35)) {
                isPresented = false
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                onFinished()
            }
        }
    }
}

// MARK: - 劫阶视觉

private struct TribulationVisualStyle {
    let challengeName: String
    let accent: Color
    let backdropColors: [Color]
    let burstColors: [Color]
    let titleGradient: [Color]
    let successTitle: String
    let failureTitle: String
    let successSubtitle: String
    let failureSubtitle: String
    let boltCount: Int
    let boltColors: [Color]
    let boltWidth: CGFloat
    let bloomScale: CGFloat
    let bloomBlur: CGFloat
    let boltDuration: Double
    let shakeCount: Int
    let shakeAmount: CGFloat
    let showOrbitRings: Bool
    let orbitCount: Int
    let orbitSpeed: Double
    let orbitColors: [Color]
    let jaggedness: CGFloat

    func makeBolts(in size: CGSize, center: CGPoint) -> [LightningBolt] {
        var bolts: [LightningBolt] = []
        for i in 0..<boltCount {
            var p = Path()
            let spread = CGFloat(i - boltCount / 2) * (48 + jaggedness * 8)
            let jitter = jaggedness * CGFloat((i % 3) - 1) * 6
            p.move(to: CGPoint(x: center.x + spread + jitter, y: center.y - 120))
            p.addLine(to: CGPoint(x: center.x + spread * 0.35, y: center.y - 40))
            p.addLine(to: CGPoint(x: center.x + spread * 0.85 + jitter * 0.5, y: center.y + 8))
            p.addLine(to: CGPoint(x: center.x + spread * 0.15, y: center.y + 95))
            if jaggedness > 1.2 {
                p.addLine(to: CGPoint(x: center.x + spread * 0.4, y: center.y + 130))
            }
            let color = boltColors[i % boltColors.count]
            bolts.append(LightningBolt(path: p, color: color, width: boltWidth))
        }
        return bolts
    }

    static func style(forBreakingFrom major: Int, outcome: TribulationOutcome) -> TribulationVisualStyle {
        let challenge = TribulationChallenge.whenBreakingFrom(major: major)
        let name = challenge?.name ?? "雷劫"
        let realm = MajorRealm.clampedMajor(major)

        switch major {
        case 1: // 筑基劫 — 青绿柔雷
            return base(
                name: name, realm: realm, outcome: outcome,
                bolts: 2, width: 2.4, jagged: 0.6,
                boltColors: [realm.primary, realm.secondary],
                bloom: 0.95, blur: 16, boltDur: 0.5, shake: (3, 4),
                rings: false, orbitN: 0, orbitSpd: 0
            )
        case 2: // 培元劫 — 木气升腾感
            return base(
                name: name, realm: realm, outcome: outcome,
                bolts: 3, width: 2.6, jagged: 0.8,
                boltColors: [realm.primary, realm.secondary, Color.white.opacity(0.8)],
                bloom: 1.0, blur: 18, boltDur: 0.45, shake: (4, 5),
                rings: true, orbitN: 1, orbitSpd: 12
            )
        case 3: // 通窍劫 — 金芒疾闪
            return base(
                name: name, realm: realm, outcome: outcome,
                bolts: 4, width: 3.0, jagged: 1.0,
                boltColors: [realm.primary, realm.secondary, Color.white],
                bloom: 1.15, blur: 14, boltDur: 0.35, shake: (5, 6),
                rings: true, orbitN: 2, orbitSpd: 28
            )
        case 4: // 金丹相关前一劫（灵寂→金丹）— 紫月柔劫
            return base(
                name: name, realm: realm, outcome: outcome,
                bolts: 3, width: 2.8, jagged: 0.7,
                boltColors: [realm.primary, realm.secondary],
                bloom: 1.05, blur: 22, boltDur: 0.48, shake: (4, 5),
                rings: true, orbitN: 2, orbitSpd: 10
            )
        case 5: // 金丹劫 — 炽烈丹火
            return base(
                name: name, realm: realm, outcome: outcome,
                bolts: 5, width: 3.2, jagged: 1.2,
                boltColors: [realm.primary, realm.secondary, Color(red: 1, green: 0.85, blue: 0.4)],
                bloom: 1.25, blur: 12, boltDur: 0.32, shake: (6, 8),
                rings: true, orbitN: 3, orbitSpd: 36
            )
        case 6: // 元神劫 — 青白神光
            return base(
                name: name, realm: realm, outcome: outcome,
                bolts: 5, width: 2.5, jagged: 1.4,
                boltColors: [realm.primary, realm.secondary, Color.white],
                bloom: 1.2, blur: 20, boltDur: 0.38, shake: (5, 7),
                rings: true, orbitN: 3, orbitSpd: 40
            )
        case 7: // 出窍/合体前 — 粉紫双旋
            return base(
                name: name, realm: realm, outcome: outcome,
                bolts: 6, width: 2.8, jagged: 1.5,
                boltColors: [realm.primary, realm.secondary, Color.white.opacity(0.9)],
                bloom: 1.3, blur: 16, boltDur: 0.3, shake: (7, 8),
                rings: true, orbitN: 3, orbitSpd: 44
            )
        default: // 8 飞升劫 — 最盛大
            return base(
                name: name, realm: realm, outcome: outcome,
                bolts: 7, width: 3.4, jagged: 1.8,
                boltColors: [
                    Color.white,
                    realm.primary,
                    realm.secondary,
                    Color(red: 0.98, green: 0.9, blue: 0.55)
                ],
                bloom: 1.45, blur: 10, boltDur: 0.28, shake: (8, 10),
                rings: true, orbitN: 4, orbitSpd: 52
            )
        }
    }

    private static func base(
        name: String,
        realm: MajorRealm,
        outcome: TribulationOutcome,
        bolts: Int,
        width: CGFloat,
        jagged: CGFloat,
        boltColors: [Color],
        bloom: CGFloat,
        blur: CGFloat,
        boltDur: Double,
        shake: (Int, CGFloat),
        rings: Bool,
        orbitN: Int,
        orbitSpd: Double
    ) -> TribulationVisualStyle {
        let failAccent = Color(red: 0.95, green: 0.3, blue: 0.35)
        let accent = outcome == .success ? realm.primary : failAccent
        let backdrop: [Color] = outcome == .success
            ? [
                Color.black.opacity(0.5),
                realm.primary.opacity(0.35),
                realm.secondary.opacity(0.25),
                Color.black.opacity(0.9)
            ]
            : [
                Color.black.opacity(0.7),
                Color(red: 0.35, green: 0.05, blue: 0.08).opacity(0.85),
                realm.primary.opacity(0.2),
                Color.black.opacity(0.92)
            ]
        let burst: [Color] = outcome == .success
            ? [
                Color.white.opacity(0.95),
                realm.secondary.opacity(0.8),
                realm.primary.opacity(0.4),
                Color.clear
            ]
            : [
                failAccent.opacity(0.55),
                Color(red: 0.35, green: 0.05, blue: 0.12).opacity(0.65),
                realm.primary.opacity(0.25),
                Color.clear
            ]
        let titleGrad: [Color] = outcome == .success
            ? [Color.white, realm.secondary, realm.primary]
            : [Color(red: 1.0, green: 0.75, blue: 0.75), Color(red: 0.65, green: 0.45, blue: 0.95)]

        return TribulationVisualStyle(
            challengeName: name,
            accent: accent,
            backdropColors: backdrop,
            burstColors: burst,
            titleGradient: titleGrad,
            successTitle: "\(name)已渡",
            failureTitle: "\(name)未消",
            successSubtitle: outcomeSubtitle(success: true, major: realm.rawValue),
            failureSubtitle: outcomeSubtitle(success: false, major: realm.rawValue),
            boltCount: bolts,
            boltColors: outcome == .success ? boltColors : [failAccent, Color.purple],
            boltWidth: width,
            bloomScale: bloom,
            bloomBlur: blur,
            boltDuration: boltDur,
            shakeCount: shake.0,
            shakeAmount: shake.1,
            showOrbitRings: rings && outcome == .success,
            orbitCount: orbitN,
            orbitSpeed: orbitSpd,
            orbitColors: [realm.primary, realm.secondary, Color.clear, realm.primary],
            jaggedness: jagged
        )
    }

    private static func outcomeSubtitle(success: Bool, major: Int) -> String {
        if success {
            switch major {
            case 1: return "根基初立，仙途可期"
            case 2: return "元气渐充，经脉通畅"
            case 3: return "窍开神朗，灵视初成"
            case 4: return "心湖如镜，妄念不生"
            case 5: return "金丹既成，道基稳固"
            case 6: return "元神初显，神识外放"
            case 7: return "形神相合，再进一步"
            default: return "天门将启，飞升在望"
            }
        }
        return "修为折损，七日后再渡"
    }
}

private struct LightningBolt {
    let path: Path
    let color: Color
    let width: CGFloat
}

#if DEBUG
private struct TribulationPreviewHost: View {
    @State private var showSuccess = false
    @State private var major = 1

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 12) {
                Stepper("劫阶 major \(major)", value: $major, in: 1...8)
                Button("预览成功雷劫") { showSuccess = true }
            }
            if showSuccess {
                TribulationOutcomeOverlay(
                    outcome: .success,
                    breakingFromMajor: major,
                    isPresented: $showSuccess
                )
            }
        }
    }
}

#Preview("Tribulation") {
    TribulationPreviewHost()
}
#endif
