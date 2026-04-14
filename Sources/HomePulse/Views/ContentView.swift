import SwiftUI
import UniformTypeIdentifiers

private struct AlertContent: Identifiable {
    let id = UUID()
    let title: String
    let message: String
}

struct ContentView: View {
    let store: HomePulseStore
    @Environment(\.scenePhase) private var scenePhase

    @State private var showFileImporter = false
    @State private var showImportFormatPopover = false
    @State private var showManageDevicesSheet = false
    @State private var showSettingsPopover = false
    @State private var selectedDeviceID: UUID?
    @State private var pendingImportedDevices: [DeviceRecord]?
    @State private var showOverwriteAlert = false
    @State private var alertContent: AlertContent?
    @State private var pulseActive = false
    @State private var pulseTask: Task<Void, Never>?

    private let gridColumns = [
        GridItem(.adaptive(minimum: 148, maximum: 220), spacing: 16, alignment: .top)
    ]

    var body: some View {
        ZStack {
            MonitorBackdropView(pulseActive: effectivePulseActive)

            VStack(spacing: 0) {
                header
                    .padding(.horizontal, 28)
                    .padding(.top, 28)
                    .padding(.bottom, 20)

                Divider()
                    .overlay(.white.opacity(0.08))

                Group {
                    if store.devices.isEmpty {
                        emptyState
                    } else {
                        deviceGrid
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    showImportFormatPopover = true
                } label: {
                    Label("Import CSV", systemImage: "square.and.arrow.down")
                }
                .popover(isPresented: $showImportFormatPopover, arrowEdge: .top) {
                    ImportFormatPopover {
                        showImportFormatPopover = false
                        showFileImporter = true
                    }
                }

                Button {
                    showManageDevicesSheet = true
                } label: {
                    Label("Edit Devices", systemImage: "slider.horizontal.3")
                }

                Button {
                    Task {
                        await store.clearMonitoringSession()
                    }
                } label: {
                    Label("Clear", systemImage: "arrow.clockwise")
                }
                .disabled(store.devices.isEmpty)

                Button {
                    showSettingsPopover.toggle()
                } label: {
                    Label("Monitoring", systemImage: "gearshape")
                }
                .popover(isPresented: $showSettingsPopover, arrowEdge: .top) {
                    MonitorSettingsPopover(pingIntervalSeconds: store.settings.pingIntervalSeconds) { interval in
                        Task {
                            await store.updatePingInterval(interval)
                        }
                    }
                }
            }
        }
        .fileImporter(
            isPresented: $showFileImporter,
            allowedContentTypes: [.commaSeparatedText, .text],
            allowsMultipleSelection: false
        ) { result in
            handleImportResult(result)
        }
        .sheet(isPresented: $showManageDevicesSheet) {
            ManageDevicesSheet(
                devices: store.devices,
                onSave: { device in
                    Task {
                        await store.saveDevice(device)
                    }
                },
                onDelete: { deviceID in
                    Task {
                        await store.deleteDevice(id: deviceID)
                    }
                },
                onClearAll: {
                    Task {
                        await store.clearAllDevices()
                    }
                },
                onDismiss: {
                    showManageDevicesSheet = false
                }
            )
        }
        .alert("Replace current device list?", isPresented: $showOverwriteAlert) {
            Button("Cancel", role: .cancel) {
                pendingImportedDevices = nil
            }
            Button("Replace", role: .destructive) {
                guard let pendingImportedDevices else {
                    return
                }
                Task {
                    await store.applyImportedDevices(pendingImportedDevices)
                }
                self.pendingImportedDevices = nil
            }
        } message: {
            Text("Importing this CSV will replace the existing \(store.devices.count) devices.")
        }
        .alert(item: $alertContent) { content in
            Alert(
                title: Text(content.title),
                message: Text(content.message),
                dismissButton: .default(Text("OK"))
            )
        }
        .onChange(of: store.heartbeatTick) { _, _ in
            runPulseSequence()
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase != .active {
                pulseTask?.cancel()
                pulseActive = false
            }
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 24) {
            VStack(alignment: .leading, spacing: 10) {
                Text("HomePulse")
                    .font(.system(size: 34, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.96))

                Text("Smart Home Overview")
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.58))
            }

            Spacer(minLength: 0)

            ViewThatFits {
                HStack(spacing: 18) {
                    summaryLine
                    cadenceLine
                }
                VStack(alignment: .trailing, spacing: 8) {
                    summaryLine
                    cadenceLine
                }
            }
        }
    }

    private var summaryLine: some View {
        HStack(spacing: 14) {
            summaryBadge(title: "Devices", value: "\(store.devices.count)", color: .white.opacity(0.75))
            summaryBadge(title: "Warning", value: "\(store.warningDeviceCount)", color: Color(red: 0.98, green: 0.79, blue: 0.28))
            summaryBadge(title: "Outage", value: "\(store.failingDeviceCount)", color: Color(red: 1.00, green: 0.33, blue: 0.36))
        }
    }

    private var cadenceLine: some View {
        HStack(spacing: 14) {
            Text("Cadence \(store.settings.pingIntervalSeconds)s")
            if let lastCycleCompletedAt = store.lastCycleCompletedAt {
                Text("Last sweep \(formattedSweepTimestamp(lastCycleCompletedAt))")
                if let lastSweepDurationSeconds = store.lastSweepDurationSeconds {
                    Text("Sweep time \(formattedSweepDuration(lastSweepDurationSeconds))")
                }
            } else {
                Text("Waiting for first sweep")
            }
        }
        .font(.system(size: 12, weight: .medium, design: .rounded))
        .foregroundStyle(.white.opacity(0.58))
        .monospacedDigit()
    }

    private func summaryBadge(title: String, value: String, color: Color) -> some View {
        HStack(spacing: 7) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
            Text("\(title) \(value)")
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.86))
        }
    }

    private var emptyState: some View {
        VStack(spacing: 22) {
            Spacer()

            Circle()
                .fill(.white.opacity(0.08))
                .frame(width: 98, height: 98)
                .overlay {
                    Image(systemName: "dot.radiowaves.left.and.right")
                        .font(.system(size: 32, weight: .medium))
                        .foregroundStyle(.white.opacity(0.72))
                }

            VStack(spacing: 10) {
                Text("No devices yet")
                    .font(.system(size: 28, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.94))

                Text("Import a CSV file or add devices manually to start monitoring your smart home.")
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.6))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 420)
            }

            HStack(spacing: 12) {
                Button("Import CSV") {
                    showImportFormatPopover = true
                }
                .buttonStyle(.borderedProminent)

                Button("Add Devices") {
                    showManageDevicesSheet = true
                }
                .buttonStyle(.bordered)
            }

            Spacer()
        }
        .padding(32)
    }

    private var deviceGrid: some View {
        ScrollView {
            LazyVGrid(columns: gridColumns, alignment: .leading, spacing: 16) {
                ForEach(store.devices) { device in
                    let state = store.deviceState(for: device)
                    DeviceTileView(
                        device: device,
                        state: state,
                        pulseActive: effectivePulseActive,
                        isPresented: Binding(
                            get: { selectedDeviceID == device.id },
                            set: { presented in
                                if !presented, selectedDeviceID == device.id {
                                    selectedDeviceID = nil
                                }
                            }
                        ),
                        metadata: store.networkMetadataByDeviceID[device.id],
                        pingIntervalSeconds: store.settings.pingIntervalSeconds,
                        onOpen: {
                            selectedDeviceID = device.id
                            Task {
                                await store.loadNetworkMetadata(for: device)
                            }
                        },
                        onRename: { newName in
                            Task {
                                await store.saveDevice(DeviceRecord(id: device.id, name: newName, ipAddress: device.ipAddress))
                            }
                        },
                        onRemove: {
                            selectedDeviceID = nil
                            Task {
                                await store.deleteDevice(id: device.id)
                            }
                        }
                    )
                }
            }
            .padding(28)
        }
        .scrollIndicators(.hidden)
    }

    private func handleImportResult(_ result: Result<[URL], Error>) {
        switch result {
        case let .success(urls):
            guard let fileURL = urls.first else {
                return
            }

            Task {
                do {
                    let data = try Data(contentsOf: fileURL)
                    let importedDevices = try store.importDevices(from: data)
                    if store.devices.isEmpty {
                        await store.applyImportedDevices(importedDevices)
                    } else {
                        pendingImportedDevices = importedDevices
                        showOverwriteAlert = true
                    }
                } catch let error as CSVDeviceImportError {
                    await MainActor.run {
                        alertContent = AlertContent(
                            title: "Import failed",
                            message: error.errorDescription ?? "The CSV file could not be imported."
                        )
                    }
                } catch {
                    await MainActor.run {
                        alertContent = AlertContent(
                            title: "Import failed",
                            message: error.localizedDescription
                        )
                    }
                }
            }
        case let .failure(error):
            alertContent = AlertContent(title: "Import failed", message: error.localizedDescription)
        }
    }

    private var effectivePulseActive: Bool {
        scenePhase == .active && pulseActive
    }

    private func runPulseSequence() {
        pulseTask?.cancel()
        pulseTask = Task {
            await MainActor.run {
                withAnimation(.easeOut(duration: 0.52)) {
                    pulseActive = true
                }
            }

            try? await Task.sleep(for: .milliseconds(550))

            if Task.isCancelled {
                return
            }

            await MainActor.run {
                withAnimation(.easeOut(duration: 0.82)) {
                    pulseActive = false
                }
            }
        }
    }

    private func formattedSweepTimestamp(_ date: Date) -> String {
        date.formatted(.dateTime.hour().minute().second())
    }

    private func formattedSweepDuration(_ durationSeconds: TimeInterval) -> String {
        if durationSeconds >= 1 {
            return "\(durationSeconds.formatted(.number.precision(.fractionLength(1))))s"
        }

        return "\((durationSeconds * 1_000).formatted(.number.precision(.fractionLength(0))))ms"
    }
}
