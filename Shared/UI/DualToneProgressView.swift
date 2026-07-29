import SwiftUI

/// 灵力进度：活动摄气段 + 心境加成段。
public struct DualToneProgressView: View {
    public var progress: Double
    public var activeFraction: Double
    public var activeTint: Color
    public var sleepTint: Color = Color(red: 0.45, green: 0.88, blue: 0.55)

    public init(
        progress: Double,
        activeFraction: Double,
        activeTint: Color,
        sleepTint: Color = Color(red: 0.45, green: 0.88, blue: 0.55)
    ) {
        self.progress = min(1, max(0, progress))
        self.activeFraction = min(1, max(0, activeFraction))
        self.activeTint = activeTint
        self.sleepTint = sleepTint
    }

    public var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let fillW = w * progress
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.primary.opacity(0.12))
                Capsule()
                    .fill(
                        LinearGradient(
                            stops: [
                                .init(color: activeTint, location: 0),
                                .init(color: activeTint, location: max(0.001, activeFraction)),
                                .init(color: sleepTint, location: max(0.001, activeFraction)),
                                .init(color: sleepTint, location: 1)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: fillW)
            }
        }
        .frame(height: 8)
    }
}
