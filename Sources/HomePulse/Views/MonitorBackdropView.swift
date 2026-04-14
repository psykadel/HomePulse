import SwiftUI

struct MonitorBackdropView: View {
    let pulseActive: Bool

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.06, green: 0.08, blue: 0.11),
                    Color(red: 0.03, green: 0.05, blue: 0.07)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            RadialGradient(
                colors: [
                    Color(red: 0.18, green: 0.30, blue: 0.42).opacity(pulseActive ? 0.42 : 0.24),
                    .clear
                ],
                center: .topTrailing,
                startRadius: 40,
                endRadius: 480
            )
            .blendMode(.screen)

            Canvas { context, size in
                var path = Path()
                let spacing: CGFloat = 92

                stride(from: 0, through: size.width, by: spacing).forEach { x in
                    path.move(to: CGPoint(x: x, y: 0))
                    path.addLine(to: CGPoint(x: x, y: size.height))
                }

                stride(from: 0, through: size.height, by: spacing).forEach { y in
                    path.move(to: CGPoint(x: 0, y: y))
                    path.addLine(to: CGPoint(x: size.width, y: y))
                }

                context.stroke(
                    path,
                    with: .color(.white.opacity(pulseActive ? 0.08 : 0.04)),
                    lineWidth: 0.65
                )
            }
        }
        .overlay {
            Rectangle()
                .fill(.black.opacity(0.18))
        }
        .ignoresSafeArea()
    }
}
