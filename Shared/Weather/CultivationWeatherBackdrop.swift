import SwiftUI

/// 修仙主界面天气动态背景（晴 / 云 / 雨 / 雪 / 雷 / 雾 / 夜）。
public struct CultivationWeatherBackdrop: View {
    let kind: WeatherBackdropKind
    var accent: Color = Color(red: 0.55, green: 0.92, blue: 0.78)
    var animate: Bool = true

    private var isPreview: Bool {
        ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"
    }

    private var timelinePaused: Bool {
        isPreview || !animate
    }

    public init(
        kind: WeatherBackdropKind,
        accent: Color = Color(red: 0.55, green: 0.92, blue: 0.78),
        animate: Bool = true
    ) {
        self.kind = kind
        self.accent = accent
        self.animate = animate
    }

    public var body: some View {
        TimelineView(.animation(minimumInterval: isPreview ? 1 : 1.0 / 24.0, paused: timelinePaused)) { timeline in
            let t = timelinePaused ? 0.0 : timeline.date.timeIntervalSinceReferenceDate
            ZStack {
                baseGradient
                atmosphericWash(time: t)
                if animate {
                    particles(time: t)
                }
                readingScrim
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    /// 底部纵向遮罩：保证内容落点对比稳定（方案 A）。
    private var readingScrim: some View {
        LinearGradient(
            colors: kind.isDark
                ? [
                    Color.clear,
                    Color.black.opacity(0.22),
                    Color.black.opacity(0.48)
                ]
                : [
                    Color.clear,
                    Color(red: 0.12, green: 0.14, blue: 0.18).opacity(0.10),
                    Color(red: 0.12, green: 0.14, blue: 0.18).opacity(0.28)
                ],
            startPoint: .top,
            endPoint: .bottom
        )
        .ignoresSafeArea()
    }

    private var baseGradient: some View {
        LinearGradient(
            colors: palette.base,
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private func atmosphericWash(time t: Double) -> some View {
        let drift = CGFloat(sin(t * 0.15) * 0.08)
        return RadialGradient(
            colors: palette.wash,
            center: UnitPoint(x: 0.5 + drift, y: 0.28),
            startRadius: 20,
            endRadius: 420
        )
        .blur(radius: 8)
        .opacity(0.85)
    }

    @ViewBuilder
    private func particles(time t: Double) -> some View {
        switch kind {
        case .clear:
            sunGlow(time: t)
        case .cloudy:
            driftingClouds(time: t, dense: false)
        case .rain:
            fallingParticles(time: t, count: 42, length: 14, speed: 90, angle: 12, color: .white.opacity(0.35))
            driftingClouds(time: t, dense: true)
        case .snow:
            fallingParticles(time: t, count: 36, length: 3, speed: 28, angle: 0, color: .white.opacity(0.7), soft: true)
        case .storm:
            fallingParticles(time: t, count: 50, length: 16, speed: 120, angle: 18, color: Color(red: 0.7, green: 0.8, blue: 1).opacity(0.4))
            lightningFlash(time: t)
        case .fog:
            fogBands(time: t)
        case .night:
            starField(time: t)
            moonGlow(time: t)
        }
    }

    private func sunGlow(time t: Double) -> some View {
        let pulse = 0.85 + 0.15 * sin(t * 0.8)
        return Circle()
            .fill(
                RadialGradient(
                    colors: [
                        Color(red: 1.0, green: 0.95, blue: 0.7).opacity(0.55 * pulse),
                        accent.opacity(0.2),
                        Color.clear
                    ],
                    center: .center,
                    startRadius: 10,
                    endRadius: 160
                )
            )
            .frame(width: 280, height: 280)
            .offset(x: 90, y: -180)
            .blur(radius: 6)
    }

    private func moonGlow(time t: Double) -> some View {
        let pulse = 0.8 + 0.2 * sin(t * 0.5)
        return Circle()
            .fill(
                RadialGradient(
                    colors: [
                        Color.white.opacity(0.5 * pulse),
                        Color(red: 0.7, green: 0.8, blue: 1).opacity(0.2),
                        Color.clear
                    ],
                    center: .center,
                    startRadius: 8,
                    endRadius: 90
                )
            )
            .frame(width: 140, height: 140)
            .offset(x: 100, y: -160)
    }

    private func driftingClouds(time t: Double, dense: Bool) -> some View {
        Canvas { context, size in
            let count = dense ? 6 : 4
            for i in 0..<count {
                let phase = t * (0.08 + Double(i) * 0.01) + Double(i) * 1.7
                let x = (phase * 40).truncatingRemainder(dividingBy: Double(size.width) + 120) - 60
                let y = 40 + Double(i) * 28 + sin(phase) * 8
                let rect = CGRect(x: x, y: y, width: 110 + Double(i % 3) * 30, height: 36)
                context.fill(
                    Path(ellipseIn: rect),
                    with: .color(Color.white.opacity(dense ? 0.18 : 0.12))
                )
            }
        }
    }

    private var particleScale: Int {
        #if os(watchOS)
        1
        #else
        2
        #endif
    }

    private func fallingParticles(
        time t: Double,
        count: Int,
        length: CGFloat,
        speed: Double,
        angle: Double,
        color: Color,
        soft: Bool = false
    ) -> some View {
        let n = max(8, count * particleScale / 2)
        return Canvas { context, size in
            let rad = angle * .pi / 180
            for i in 0..<n {
                let seed = Double(i) * 17.13
                let x0 = (seed * 37).truncatingRemainder(dividingBy: Double(size.width))
                let travel = (t * speed + seed * 50).truncatingRemainder(dividingBy: Double(size.height) + 40)
                let x = x0 + travel * sin(rad)
                let y = travel * cos(rad) - 20
                if soft {
                    let r: CGFloat = 2.2
                    context.fill(
                        Path(ellipseIn: CGRect(x: x - Double(r), y: y - Double(r), width: Double(r * 2), height: Double(r * 2))),
                        with: .color(color)
                    )
                } else {
                    var p = Path()
                    p.move(to: CGPoint(x: x, y: y))
                    p.addLine(to: CGPoint(x: x + Double(length) * sin(rad), y: y + Double(length) * cos(rad)))
                    context.stroke(p, with: .color(color), lineWidth: 1.2)
                }
            }
        }
    }

    private func lightningFlash(time t: Double) -> some View {
        let flash = max(0, sin(t * 6.5))
        // 仅上半区轻闪，避免盖住阅读区
        return VStack(spacing: 0) {
            Rectangle()
                .fill(Color.white.opacity(flash > 0.92 ? 0.12 : 0))
                .frame(maxHeight: .infinity)
            Color.clear
                .frame(maxHeight: .infinity)
        }
        .ignoresSafeArea()
    }

    private func fogBands(time t: Double) -> some View {
        Canvas { context, size in
            for i in 0..<5 {
                let phase = t * 0.12 + Double(i) * 0.9
                let y = 80 + Double(i) * 70 + sin(phase) * 12
                let rect = CGRect(x: -40, y: y, width: size.width + 80, height: 50)
                context.fill(Path(ellipseIn: rect), with: .color(Color.white.opacity(0.1)))
            }
        }
        .blur(radius: 12)
    }

    private func starField(time t: Double) -> some View {
        let stars = 12 * particleScale
        return Canvas { context, size in
            for i in 0..<stars {
                let x = (Double(i) * 97.3).truncatingRemainder(dividingBy: Double(size.width))
                let y = (Double(i) * 53.1).truncatingRemainder(dividingBy: Double(size.height) * 0.7)
                let twinkle = 0.25 + 0.55 * abs(sin(t * 1.2 + Double(i)))
                let r = 1.0 + (i % 3 == 0 ? 0.8 : 0)
                context.fill(
                    Path(ellipseIn: CGRect(x: x, y: y, width: r * 2, height: r * 2)),
                    with: .color(Color.white.opacity(twinkle))
                )
            }
        }
    }

    private var palette: (base: [Color], wash: [Color]) {
        switch kind {
        case .clear:
            return (
                [Color(red: 0.62, green: 0.82, blue: 0.88), Color(red: 0.86, green: 0.92, blue: 0.86), Color(red: 0.72, green: 0.86, blue: 0.82)],
                [accent.opacity(0.22), CultivationChrome.gold.opacity(0.12), Color.clear]
            )
        case .cloudy:
            return (
                [Color(red: 0.70, green: 0.78, blue: 0.82), Color(red: 0.82, green: 0.86, blue: 0.86), Color(red: 0.74, green: 0.80, blue: 0.80)],
                [Color.white.opacity(0.15), CultivationChrome.gold.opacity(0.08), Color.clear]
            )
        case .rain:
            return (
                [Color(red: 0.42, green: 0.52, blue: 0.58), Color(red: 0.52, green: 0.62, blue: 0.66), Color(red: 0.38, green: 0.48, blue: 0.52)],
                [Color(red: 0.35, green: 0.55, blue: 0.58).opacity(0.35), Color.clear]
            )
        case .snow:
            return (
                [Color(red: 0.78, green: 0.86, blue: 0.90), Color(red: 0.90, green: 0.94, blue: 0.95), Color(red: 0.80, green: 0.88, blue: 0.90)],
                [Color.white.opacity(0.28), CultivationChrome.gold.opacity(0.08), Color.clear]
            )
        case .storm:
            return (
                [Color(red: 0.22, green: 0.22, blue: 0.32), Color(red: 0.30, green: 0.26, blue: 0.40), Color(red: 0.16, green: 0.16, blue: 0.24)],
                [Color(red: 0.45, green: 0.38, blue: 0.72).opacity(0.35), CultivationChrome.gold.opacity(0.08), Color.clear]
            )
        case .fog:
            return (
                [Color(red: 0.72, green: 0.78, blue: 0.76), Color(red: 0.82, green: 0.86, blue: 0.84), Color(red: 0.68, green: 0.74, blue: 0.72)],
                [Color.white.opacity(0.22), Color.clear]
            )
        case .night:
            return (
                [Color(red: 0.06, green: 0.08, blue: 0.16), Color(red: 0.10, green: 0.12, blue: 0.24), Color(red: 0.04, green: 0.06, blue: 0.12)],
                [accent.opacity(0.14), CultivationChrome.gold.opacity(0.08), Color.clear]
            )
        }
    }
}
