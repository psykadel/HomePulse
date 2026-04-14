import AppKit
import SwiftUI

struct DeviceDiagnosticsPopover: View {
    let device: DeviceRecord
    let state: DeviceSessionState
    let metadata: NetworkMetadata?
    let pingIntervalSeconds: Int
    let onRename: (String) -> Void
    let onRemove: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var isEditingName = false
    @State private var draftName: String
    @State private var showRemoveConfirmation = false

    init(
        device: DeviceRecord,
        state: DeviceSessionState,
        metadata: NetworkMetadata?,
        pingIntervalSeconds: Int,
        onRename: @escaping (String) -> Void,
        onRemove: @escaping () -> Void
    ) {
        self.device = device
        self.state = state
        self.metadata = metadata
        self.pingIntervalSeconds = pingIntervalSeconds
        self.onRename = onRename
        self.onRemove = onRemove
        _draftName = State(initialValue: device.name)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                if isEditingName {
                    TextField("Device Name", text: $draftName)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                } else {
                    Text(device.name)
                        .font(.system(size: 22, weight: .semibold, design: .rounded))
                        .foregroundStyle(.primary)
                }

                Text(device.ipAddress)
                    .font(.system(size: 13, weight: .medium, design: .monospaced))
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 12) {
                MetricBlock(title: "Failures", value: "\(state.failedPings)")
                MetricBlock(title: "Success", value: state.totalPings == 0 ? "No data" : state.successPercentage.formatted(.percent.precision(.fractionLength(0))))
                MetricBlock(title: "Streak", value: "\(state.consecutiveSuccesses)")
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Recent Pattern")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)
                    .textCase(.uppercase)

                if state.recentSamples.isEmpty {
                    Text("No pings recorded yet.")
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                } else {
                    RecentPatternView(samples: state.recentSamples)
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 10) {
                if state.warmupPingsRemaining > 0 {
                    DetailRow(label: "Warm-up", value: "\(state.warmupPingsRemaining) ping(s) remaining")
                }
                DetailRow(label: "Last RTT", value: formattedRTT(state.lastRoundTripMilliseconds))
                DetailRow(label: "Ping range", value: state.pingRangeDescription)
                DetailRow(label: "Failure streak", value: "\(state.consecutiveFailures)")
                DetailRow(label: "First failure", value: formattedDate(state.firstFailureAt))
                DetailRow(label: "Last failure", value: formattedDate(state.lastFailureAt))
                DetailRow(label: "Last success", value: formattedDate(state.lastSuccessAt))

                if let failureMessage = state.lastFailureMessage, !failureMessage.isEmpty {
                    DetailRow(label: "Latest error", value: failureMessage)
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 10) {
                DetailRow(label: "Reverse DNS", value: metadata?.reverseDNSName ?? "Unavailable")
                DetailRow(label: "MAC address", value: metadata?.macAddress ?? "Unavailable")
            }

            Divider()

            if isEditingName {
                HStack(spacing: 10) {
                    Button("Save") {
                        let trimmedName = draftName.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmedName.isEmpty else {
                            return
                        }
                        onRename(trimmedName)
                        isEditingName = false
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(draftName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                    Button("Cancel") {
                        draftName = device.name
                        isEditingName = false
                    }
                    .buttonStyle(.bordered)
                }
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        Button("Copy Diagnostics") {
                            copyToPasteboard(diagnosticsText)
                        }
                        .buttonStyle(.borderedProminent)

                        Button("Copy IP") {
                            copyToPasteboard(device.ipAddress)
                        }
                        .buttonStyle(.bordered)

                        Button("Copy MAC") {
                            copyToPasteboard(metadata?.macAddress ?? "")
                        }
                        .buttonStyle(.bordered)
                        .disabled(metadata?.macAddress?.isEmpty != false)
                    }

                    HStack(spacing: 10) {
                        Button("Rename") {
                            draftName = device.name
                            isEditingName = true
                        }
                        .buttonStyle(.bordered)

                        Button("Remove", role: .destructive) {
                            showRemoveConfirmation = true
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }
        }
        .padding(22)
        .frame(width: 380)
        .background(.regularMaterial)
        .alert("Remove this device?", isPresented: $showRemoveConfirmation) {
            Button("Cancel", role: .cancel) {}
            Button("Remove", role: .destructive) {
                onRemove()
                dismiss()
            }
        } message: {
            Text("This removes \(device.name) from monitoring.")
        }
    }

    private func formattedRTT(_ roundTripMilliseconds: Double?) -> String {
        guard let roundTripMilliseconds else {
            return "Unavailable"
        }

        return "\(roundTripMilliseconds.formatted(.number.precision(.fractionLength(1)))) ms"
    }

    private func formattedDate(_ date: Date?) -> String {
        guard let date else {
            return "Unavailable"
        }

        return date.formatted(date: .abbreviated, time: .standard)
    }

    private func copyToPasteboard(_ value: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(value, forType: .string)
    }

    private var diagnosticsText: String {
        let lines: [String] = [
            "HomePulse Diagnostics",
            "Device: \(device.name)",
            "IP Address: \(device.ipAddress)",
            "Status: \(state.visualStatus.rawValue.capitalized)",
            "Monitoring cadence: every \(pingIntervalSeconds) seconds",
            "Warm-up pings remaining: \(state.warmupPingsRemaining)",
            "Observed pings: \(state.observedPings)",
            "Total pings: \(state.totalPings)",
            "Failed pings: \(state.failedPings)",
            "Success percentage: \(state.totalPings == 0 ? "No data" : state.successPercentage.formatted(.percent.precision(.fractionLength(1))))",
            "Success streak: \(state.consecutiveSuccesses)",
            "Failure streak: \(state.consecutiveFailures)",
            "Last RTT: \(formattedRTT(state.lastRoundTripMilliseconds))",
            "Ping range: \(state.pingRangeDescription)",
            "First failure: \(formattedDate(state.firstFailureAt))",
            "Last failure: \(formattedDate(state.lastFailureAt))",
            "Last success: \(formattedDate(state.lastSuccessAt))",
            "Latest error: \(state.lastFailureMessage ?? "Unavailable")",
            "Reverse DNS: \(metadata?.reverseDNSName ?? "Unavailable")",
            "MAC address: \(metadata?.macAddress ?? "Unavailable")",
            "Recent pattern: \(state.recentPatternSummary)",
            "Recent samples:",
            state.recentSampleLines.joined(separator: "\n")
        ]

        return lines.joined(separator: "\n")
    }
}

private struct MetricBlock: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)

            Text(value)
                .font(.system(size: 20, weight: .semibold, design: .rounded))
                .foregroundStyle(.primary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct DetailRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Text(label)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(.secondary)
                .frame(width: 90, alignment: .leading)

            Text(value)
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .textSelection(.enabled)
        }
    }
}
