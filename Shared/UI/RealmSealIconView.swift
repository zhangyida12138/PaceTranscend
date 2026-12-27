import SwiftUI

/// 境界印章图标：同一构图，按大境界切换不同动态动画，小境界调节强度。
public struct RealmSealIconView: View {
    let major: MajorRealm
    let minor: MinorRealmStage
    var size: CGFloat = 72
    /// 表盘极小时可关粒子以省算力。
    var showMistParticles: Bool = true

    private var isPreview: Bool {
        ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"
    }

    private var aura: Double {
        let boost: Double
        switch major.rawValue {
        case 10...12: boost = 1.22
        case 7...9: boost = 1.18
        case 4...6: boost = 1.06
        default: boost = 1.0
        }
        return min(1.25, minor.auraStrength * boost)
    }

    public init(major: MajorRealm, minor: MinorRealmStage, size: CGFloat = 72, showMistParticles: Bool = true) {
        self.major = major
        self.minor = minor
        self.size = size
        self.showMistParticles = showMistParticles
    }

    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduced

    public var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 18.0, paused: isPreview || !showMistParticles || phase != .active || reduced)) { timeline in
            let t = isPreview ? 0.0 : timeline.date.timeIntervalSinceReferenceDate
            sealContent(time: t)
        }
        .frame(width: size * 1.45, height: size * 1.45)
        .accessibilityLabel(Text("\(major.title) \(minor.title)"))
    }

    @ViewBuilder
    private func sealContent(time t: Double) -> some View {
        let motion = SealMotion.params(for: major, time: t, aura: aura)
        ZStack {
            // 外晕
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            major.secondary.opacity(0.55 * aura * motion.glow),
                            major.primary.opacity(0.22 * aura),
                            Color.clear,
                        ],
                        center: .center,
                        startRadius: size * 0.08,
                        endRadius: size * 0.62
                    )
                )
                .frame(width: size * 1.35, height: size * 1.35)
                .blur(radius: size * 0.08)
                .scaleEffect(motion.auraScale)

            // 旋转气环
            Circle()
                .stroke(
                    AngularGradient(
                        colors: [
                            major.primary.opacity(0.95),
                            major.secondary.opacity(0.25),
                            major.primary.opacity(0.95),
                        ],
                        center: .center
                    ),
                    lineWidth: max(2, size * 0.04)
                )
                .frame(width: size * 1.05, height: size * 1.05)
                .rotationEffect(.degrees(motion.ringRotation))
                .blur(radius: 0.8)
                .opacity(0.85 + 0.15 * motion.glow)

            // 第二环（高境界）
            if motion.secondRing {
                Circle()
                    .stroke(
                        AngularGradient(
                            colors: [
                                major.secondary.opacity(0.8),
                                Color.clear,
                                major.primary.opacity(0.7),
                                Color.clear,
                            ],
                            center: .center
                        ),
                        lineWidth: max(1.5, size * 0.025)
                    )
                    .frame(width: size * 1.18, height: size * 1.18)
                    .rotationEffect(.degrees(-motion.ringRotation * 1.35))
            }

            // 射线 / 电弧等境界特效
            realmAccentOverlay(motion: motion)

            // 玉质底
            Circle()
                .fill(
                    LinearGradient(
                        colors: [
                            major.secondary.opacity(0.55),
                            major.primary.opacity(0.42),
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: size, height: size)
                .overlay {
                    Circle()
                        .strokeBorder(Color.white.opacity(0.35), lineWidth: 1)
                }
                .shadow(color: major.primary.opacity(0.45 + 0.25 * motion.glow), radius: size * 0.12, y: size * 0.04)
                .scaleEffect(motion.coreScale)
                .offset(x: motion.shakeX, y: motion.shakeY)

            MinorTickRing(stage: minor, size: size)

            Image(systemName: major.symbolName)
                .font(.system(size: size * 0.38, weight: .light, design: .rounded))
                .symbolRenderingMode(.palette)
                .foregroundStyle(
                    Color.white.opacity(0.95),
                    major.primary.opacity(0.95)
                )
                .shadow(color: major.secondary.opacity(0.85), radius: size * 0.06)
                .scaleEffect(motion.symbolScale)
                .rotationEffect(.degrees(motion.symbolRotation))
                .offset(y: motion.symbolBob)

            if showMistParticles {
                MistParticles(
                    color: major.mist,
                    size: size,
                    style: motion.particleStyle,
                    time: t,
                    aura: aura
                )
            }
        }
    }

    @ViewBuilder
    private func realmAccentOverlay(motion: SealMotion) -> some View {
        switch major {
        case .aperture:
            // 开光：旋转日芒
            ForEach(0..<8, id: \.self) { i in
                Capsule()
                    .fill(major.primary.opacity(0.25 + 0.2 * motion.glow))
                    .frame(width: size * 0.04, height: size * (0.22 + 0.06 * motion.glow))
                    .offset(y: -size * 0.58)
                    .rotationEffect(.degrees(Double(i) * 45 + motion.ringRotation * 0.4))
            }
        case .goldenCore:
            // 金丹：内圈缓转
            Circle()
                .stroke(major.secondary.opacity(0.55), lineWidth: max(1.5, size * 0.03))
                .frame(width: size * 0.62, height: size * 0.62)
                .rotationEffect(.degrees(motion.ringRotation * 0.6))
        case .tribulation:
            // 渡劫：间歇电弧闪
            if motion.flash > 0.55 {
                ForEach(0..<3, id: \.self) { i in
                    Capsule()
                        .fill(Color.white.opacity(0.55 * motion.flash))
                        .frame(width: 1.5, height: size * 0.35)
                        .offset(x: CGFloat(i - 1) * size * 0.12, y: -size * 0.15)
                        .rotationEffect(.degrees(Double(i - 1) * 18))
                        .blur(radius: 0.5)
                }
            }
        case .ascension:
            // 飞升：上升光柱暗示
            Capsule()
                .fill(
                    LinearGradient(
                        colors: [major.primary.opacity(0.0), major.primary.opacity(0.35 * motion.glow), Color.clear],
                        startPoint: .bottom,
                        endPoint: .top
                    )
                )
                .frame(width: size * 0.18, height: size * 0.7)
                .offset(y: -size * 0.15 + motion.symbolBob)
                .blur(radius: 2)
        default:
            EmptyView()
        }
    }
}

// MARK: - 按境界驱动的运动参数

private struct SealMotion {
    var ringRotation: Double
    var auraScale: CGFloat
    var coreScale: CGFloat
    var symbolScale: CGFloat
    var symbolRotation: Double
    var symbolBob: CGFloat
    var glow: Double
    var shakeX: CGFloat
    var shakeY: CGFloat
    var flash: Double
    var secondRing: Bool
    var particleStyle: MistParticles.Style

    static func params(for major: MajorRealm, time t: Double, aura: Double) -> SealMotion {
        let a = aura
        switch major {
        case .qiIntroduction:
            // 引气：轻柔呼吸 + 慢旋风
            let breath = 0.5 + 0.5 * sin(t * 1.1)
            return SealMotion(
                ringRotation: t * 18,
                auraScale: 1.0 + CGFloat(0.05 * breath * a),
                coreScale: 1.0 + CGFloat(0.02 * breath),
                symbolScale: 1.0 + CGFloat(0.04 * breath),
                symbolRotation: sin(t * 0.8) * 6,
                symbolBob: 0,
                glow: 0.55 + 0.45 * breath,
                shakeX: 0, shakeY: 0, flash: 0,
                secondRing: false,
                particleStyle: .swirl
            )
        case .foundation:
            // 筑基：稳重起伏，如木生
            let breath = 0.5 + 0.5 * sin(t * 0.85)
            return SealMotion(
                ringRotation: t * 10,
                auraScale: 1.0 + CGFloat(0.04 * breath * a),
                coreScale: 1.0 + CGFloat(0.015 * breath),
                symbolScale: 1.0 + CGFloat(0.03 * sin(t * 0.85)),
                symbolRotation: 0,
                symbolBob: CGFloat(sin(t * 0.85) * 1.5),
                glow: 0.5 + 0.4 * breath,
                shakeX: 0, shakeY: 0, flash: 0,
                secondRing: false,
                particleStyle: .rise
            )
        case .aperture:
            // 开光：日轮疾转、光芒外扩
            let pulse = 0.5 + 0.5 * sin(t * 2.0)
            return SealMotion(
                ringRotation: t * 42,
                auraScale: 1.02 + CGFloat(0.07 * pulse * a),
                coreScale: 1.0 + CGFloat(0.03 * pulse),
                symbolScale: 1.0 + CGFloat(0.05 * pulse),
                symbolRotation: t * 12,
                symbolBob: 0,
                glow: 0.65 + 0.35 * pulse,
                shakeX: 0, shakeY: 0, flash: 0,
                secondRing: true,
                particleStyle: .spark
            )
        case .tranquility:
            // 灵寂：极慢、月相感漂浮
            let wave = 0.5 + 0.5 * sin(t * 0.55)
            return SealMotion(
                ringRotation: t * 8,
                auraScale: 1.0 + CGFloat(0.035 * wave * a),
                coreScale: 1.0,
                symbolScale: 1.0 + CGFloat(0.02 * wave),
                symbolRotation: sin(t * 0.4) * 4,
                symbolBob: CGFloat(sin(t * 0.55) * 2.2),
                glow: 0.4 + 0.5 * wave,
                shakeX: 0, shakeY: 0, flash: 0,
                secondRing: false,
                particleStyle: .drift
            )
        case .goldenCore:
            // 金丹：双环对转、核心脉动
            let beat = 0.5 + 0.5 * sin(t * 2.4)
            return SealMotion(
                ringRotation: t * 28,
                auraScale: 1.0 + CGFloat(0.06 * beat * a),
                coreScale: 1.0 + CGFloat(0.04 * beat),
                symbolScale: 1.0 + CGFloat(0.06 * beat),
                symbolRotation: -t * 16,
                symbolBob: 0,
                glow: 0.7 + 0.3 * beat,
                shakeX: 0, shakeY: 0, flash: 0,
                secondRing: true,
                particleStyle: .orbit
            )
        case .nascentSoul:
            // 元神：灵光游走、飘逸
            let wave = 0.5 + 0.5 * sin(t * 1.6)
            return SealMotion(
                ringRotation: t * 32,
                auraScale: 1.03 + CGFloat(0.05 * wave * a),
                coreScale: 1.0 + CGFloat(0.025 * wave),
                symbolScale: 1.0 + CGFloat(0.05 * sin(t * 1.6 + 1)),
                symbolRotation: sin(t * 1.2) * 10,
                symbolBob: CGFloat(sin(t * 1.4) * 2.8),
                glow: 0.6 + 0.4 * wave,
                shakeX: CGFloat(sin(t * 1.1) * 0.8),
                shakeY: CGFloat(cos(t * 0.9) * 0.8),
                flash: 0,
                secondRing: true,
                particleStyle: .spark
            )
        case .union:
            // 合体：双旋对称
            let wave = 0.5 + 0.5 * sin(t * 1.3)
            return SealMotion(
                ringRotation: t * 24,
                auraScale: 1.0 + CGFloat(0.045 * wave * a),
                coreScale: 1.0 + CGFloat(0.02 * wave),
                symbolScale: 1.0 + CGFloat(0.03 * wave),
                symbolRotation: sin(t) * 8,
                symbolBob: 0,
                glow: 0.55 + 0.4 * wave,
                shakeX: 0, shakeY: 0, flash: 0,
                secondRing: true,
                particleStyle: .dualOrbit
            )
        case .tribulation:
            // 渡劫：电闪 + 微颤
            let flash = max(0, sin(t * 7.5))
            let tremor = flash > 0.7 ? 1.0 : 0.15
            return SealMotion(
                ringRotation: t * 50,
                auraScale: 1.0 + CGFloat(0.08 * flash * a),
                coreScale: 1.0 + CGFloat(0.03 * flash),
                symbolScale: 1.0 + CGFloat(0.04 * flash),
                symbolRotation: sin(t * 9) * 3 * tremor,
                symbolBob: 0,
                glow: 0.45 + 0.55 * flash,
                shakeX: CGFloat(sin(t * 22) * 1.6 * tremor),
                shakeY: CGFloat(cos(t * 19) * 1.2 * tremor),
                flash: flash,
                secondRing: true,
                particleStyle: .spark
            )
        case .ascension:
            // 大乘：升腾、庄严慢旋
            let wave = 0.5 + 0.5 * sin(t * 1.0)
            return SealMotion(
                ringRotation: t * 14,
                auraScale: 1.04 + CGFloat(0.07 * wave * a),
                coreScale: 1.0 + CGFloat(0.025 * wave),
                symbolScale: 1.0 + CGFloat(0.04 * wave),
                symbolRotation: t * 6,
                symbolBob: CGFloat(-2.5 + sin(t * 1.0) * 2.0),
                glow: 0.75 + 0.25 * wave,
                shakeX: 0, shakeY: 0, flash: 0,
                secondRing: true,
                particleStyle: .ascend
            )
        case .voidRefinement:
            // 炼虚：气流缠绕、略快旋
            let wave = 0.5 + 0.5 * sin(t * 1.5)
            return SealMotion(
                ringRotation: t * 32,
                auraScale: 1.02 + CGFloat(0.06 * wave * a),
                coreScale: 1.0 + CGFloat(0.03 * wave),
                symbolScale: 1.0 + CGFloat(0.045 * wave),
                symbolRotation: t * -10,
                symbolBob: CGFloat(sin(t * 1.8) * 2.2),
                glow: 0.65 + 0.3 * wave,
                shakeX: 0, shakeY: 0, flash: 0,
                secondRing: true,
                particleStyle: .spark
            )
        case .trueCave:
            // 洞真：沉稳脉动
            let wave = 0.5 + 0.5 * sin(t * 0.9)
            return SealMotion(
                ringRotation: t * 10,
                auraScale: 1.03 + CGFloat(0.05 * wave * a),
                coreScale: 1.0 + CGFloat(0.02 * wave),
                symbolScale: 1.0 + CGFloat(0.03 * wave),
                symbolRotation: sin(t * 0.7) * 6,
                symbolBob: 0,
                glow: 0.7 + 0.25 * wave,
                shakeX: 0, shakeY: 0, flash: 0,
                secondRing: true,
                particleStyle: .dualOrbit
            )
        case .immortalDao:
            // 证道：金辉升腾
            let wave = 0.5 + 0.5 * sin(t * 1.1)
            return SealMotion(
                ringRotation: t * 12,
                auraScale: 1.06 + CGFloat(0.08 * wave * a),
                coreScale: 1.0 + CGFloat(0.03 * wave),
                symbolScale: 1.0 + CGFloat(0.05 * wave),
                symbolRotation: t * 5,
                symbolBob: CGFloat(-3.0 + sin(t * 1.0) * 2.2),
                glow: 0.8 + 0.2 * wave,
                shakeX: 0, shakeY: 0, flash: 0,
                secondRing: true,
                particleStyle: .ascend
            )
        }
    }
}

// MARK: - 小境界刻度

private struct MinorTickRing: View {
    let stage: MinorRealmStage
    let size: CGFloat

    var body: some View {
        ZStack {
            ForEach(0..<4, id: \.self) { index in
                Capsule()
                    .fill(Color.white.opacity(index < stage.rawValue ? 0.55 : 0.12))
                    .frame(width: size * 0.06, height: size * 0.16)
                    .offset(y: -size * 0.42)
                    .rotationEffect(.degrees(Double(index) * 90))
            }
        }
    }
}

// MARK: - 粒子（按风格）

private struct MistParticles: View {
    enum Style {
        case swirl, rise, spark, drift, orbit, dualOrbit, ascend
    }

    let color: Color
    let size: CGFloat
    let style: Style
    let time: Double
    let aura: Double

    var body: some View {
        Canvas { context, canvasSize in
            let center = CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2)
            let count = style == .spark || style == .ascend ? 14 : 10
            for i in 0..<count {
                let p = point(i: i, center: center)
                let alpha = 0.12 + 0.14 * aura * (0.5 + 0.5 * sin(time + Double(i)))
                let r: CGFloat = style == .spark ? 1.6 : 2.2
                let dot = CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)
                context.fill(Path(ellipseIn: dot), with: .color(color.opacity(alpha)))
            }
        }
        .allowsHitTesting(false)
        .frame(width: size * 1.45, height: size * 1.45)
    }

    private func point(i: Int, center: CGPoint) -> CGPoint {
        let phase = time + Double(i) * 0.65
        switch style {
        case .swirl:
            let r = size * (0.32 + 0.1 * sin(phase * 0.9))
            let angle = phase * 0.7 + Double(i) * 0.55
            return CGPoint(x: center.x + CGFloat(cos(angle)) * r, y: center.y + CGFloat(sin(angle)) * r * 0.85)
        case .rise:
            let x = center.x + CGFloat(sin(Double(i) * 1.1 + time * 0.4)) * size * 0.28
            let y = center.y + size * 0.35 - CGFloat((time * 12 + Double(i) * 9).truncatingRemainder(dividingBy: size * 0.7))
            return CGPoint(x: x, y: y)
        case .spark:
            let r = size * (0.28 + 0.2 * abs(sin(phase * 1.4)))
            let angle = phase * 1.3 + Double(i) * 0.45
            return CGPoint(x: center.x + CGFloat(cos(angle)) * r, y: center.y + CGFloat(sin(angle)) * r)
        case .drift:
            let x = center.x + CGFloat(sin(phase * 0.35 + Double(i))) * size * 0.35
            let y = center.y + CGFloat(cos(phase * 0.28 + Double(i) * 0.7)) * size * 0.28
            return CGPoint(x: x, y: y)
        case .orbit:
            let r = size * (0.38 + 0.05 * sin(phase))
            let angle = phase * 1.1 + Double(i) * (.pi * 2 / 10)
            return CGPoint(x: center.x + CGFloat(cos(angle)) * r, y: center.y + CGFloat(sin(angle)) * r)
        case .dualOrbit:
            let ring = i % 2 == 0 ? 1.0 : -1.0
            let r = size * (0.34 + 0.06 * Double(i % 3) * 0.1)
            let angle = phase * 1.0 * ring + Double(i) * 0.5
            return CGPoint(x: center.x + CGFloat(cos(angle)) * r, y: center.y + CGFloat(sin(angle)) * r * 0.9)
        case .ascend:
            let x = center.x + CGFloat(sin(Double(i) * 0.9 + time * 0.5)) * size * 0.22
            let cycle = (time * 18 + Double(i) * 11).truncatingRemainder(dividingBy: Double(size) * 0.85)
            let y = center.y + size * 0.4 - CGFloat(cycle)
            return CGPoint(x: x, y: y)
        }
    }
}

#if DEBUG
#Preview("Seal icons") {
    ScrollView {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 16)], spacing: 24) {
            ForEach(MajorRealm.allCases, id: \.rawValue) { major in
                VStack(spacing: 8) {
                    RealmSealIconView(major: major, minor: .peak, size: 80)
                    Text(major.title)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding()
    }
}
#endif
