import SwiftUI

struct MonitorSettingsPopover: View {
    let pingIntervalSeconds: Int
    let onIntervalChange: (Int) -> Void

    @State private var draftInterval: Int

    init(pingIntervalSeconds: Int, onIntervalChange: @escaping (Int) -> Void) {
        self.pingIntervalSeconds = pingIntervalSeconds
        self.onIntervalChange = onIntervalChange
        _draftInterval = State(initialValue: pingIntervalSeconds)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Monitoring")
                .font(.system(size: 18, weight: .semibold, design: .rounded))

            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Ping interval")
                    Spacer()
                    Text("\(draftInterval)s")
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }

                Stepper(value: $draftInterval, in: MonitorSettings.allowedIntervalRange) {
                    EmptyView()
                }
                .labelsHidden()

                Text("HomePulse tries each device once per cycle. The default is every 5 seconds.")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Button("Apply") {
                onIntervalChange(draftInterval)
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(20)
        .frame(width: 280)
        .onChange(of: pingIntervalSeconds) { _, newValue in
            draftInterval = newValue
        }
    }
}
