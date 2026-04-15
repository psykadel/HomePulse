import SwiftUI

struct DeviceTileView: View {
    let device: DeviceRecord
    let state: DeviceSessionState
    let pulseActive: Bool
    let isPresented: Binding<Bool>
    let metadata: NetworkMetadata?
    let pingIntervalSeconds: Int
    let onOpen: () -> Void
    let onRename: (String) -> Void
    let onRemove: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: onOpen) {
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .fill(tileGradient)

                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .strokeBorder(borderColor, lineWidth: isHovered ? 1.4 : 1)
                    .shadow(color: statusColor.opacity(pulseActive ? 0.18 : 0.08), radius: pulseActive ? 8 : 3)

                if hasAnySessionIssues {
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .strokeBorder(issueOutlineColor, lineWidth: isHovered ? 2.8 : 2.2)
                }

                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .top) {
                        Circle()
                            .fill(statusColor)
                            .frame(width: 12, height: 12)
                            .shadow(color: statusColor.opacity(0.36), radius: pulseActive ? 6 : 2)
                            .overlay {
                                Circle()
                                    .stroke(statusColor.opacity(0.30), lineWidth: pulseActive ? 2.8 : 1.0)
                                    .scaleEffect(pulseActive ? 1.55 : 1.0)
                                    .opacity(pulseActive ? 0.28 : 0.0)
                            }

                        Spacer()

                        Text(successRateLabel)
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.68))
                            .monospacedDigit()
                    }

                    Spacer()

                    VStack(alignment: .leading, spacing: 8) {
                        Text(device.name)
                            .font(.system(size: 20, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.96))
                            .multilineTextAlignment(.leading)
                            .lineLimit(2)
                            .minimumScaleFactor(0.76)

                        Text(device.ipAddress)
                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.7))
                            .lineLimit(1)

                        statusFootnote
                    }
                }
                .padding(20)
            }
            .aspectRatio(1, contentMode: .fit)
            .shadow(color: .black.opacity(isHovered ? 0.22 : 0.15), radius: isHovered ? 14 : 8, y: 8)
            .scaleEffect(isHovered ? 1.014 : 1)
            .animation(.spring(response: 0.28, dampingFraction: 0.82), value: isHovered)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovered = hovering
        }
        .popover(isPresented: isPresented, arrowEdge: .bottom) {
            DeviceDiagnosticsPopover(
                device: device,
                state: state,
                metadata: metadata,
                pingIntervalSeconds: pingIntervalSeconds,
                onRename: onRename,
                onRemove: onRemove
            )
        }
    }

    private var statusColor: Color {
        switch state.visualStatus {
        case .idle:
            return Color.white.opacity(0.42)
        case .healthy:
            return Color(red: 0.36, green: 0.93, blue: 0.62)
        case .warning:
            return Color(red: 0.98, green: 0.79, blue: 0.28)
        case .failing:
            return Color(red: 1.00, green: 0.33, blue: 0.36)
        }
    }

    private var tileGradient: LinearGradient {
        let top: Color
        let bottom: Color

        switch state.visualStatus {
        case .idle:
            top = Color(red: 0.18, green: 0.20, blue: 0.24)
            bottom = Color(red: 0.11, green: 0.13, blue: 0.17)
        case .healthy:
            top = Color(red: 0.16, green: 0.32, blue: 0.25)
            bottom = Color(red: 0.09, green: 0.16, blue: 0.12)
        case .warning:
            top = Color(red: 0.35, green: 0.27, blue: 0.13)
            bottom = Color(red: 0.18, green: 0.12, blue: 0.06)
        case .failing:
            top = Color(red: 0.36, green: 0.15, blue: 0.18)
            bottom = Color(red: 0.18, green: 0.06, blue: 0.08)
        }

        return LinearGradient(colors: [top, bottom], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    private var borderColor: Color {
        statusColor.opacity(isHovered ? 0.72 : 0.36)
    }

    private var hasAnySessionIssues: Bool {
        state.totalPings > 0 && state.successPercentage < 1
    }

    private var issueOutlineColor: Color {
        Color(red: 0.98, green: 0.79, blue: 0.28).opacity(isHovered ? 0.98 : 0.9)
    }

    @ViewBuilder
    private var statusFootnote: some View {
        switch state.visualStatus {
        case .idle:
            Text("Waiting for first ping")
                .foregroundStyle(.white.opacity(0.58))
        case .healthy:
            Text("All pings good")
                .foregroundStyle(.white.opacity(0.64))
        case .warning:
            Text(state.consecutiveFailures == 0 ? "Recovered this session" : "Recent ping miss")
                .foregroundStyle(.white.opacity(0.64))
        case .failing:
            Text("Ongoing failure")
                .foregroundStyle(.white.opacity(0.68))
        }
    }

    private var successRateLabel: String {
        guard state.totalPings > 0 else {
            return "--"
        }

        return state.successPercentage.formatted(.percent.precision(.fractionLength(0)))
    }
}
