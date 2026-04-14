import Foundation
import Observation

@MainActor
@Observable
final class HomePulseStore {
    var devices: [DeviceRecord] = []
    var settings = MonitorSettings()
    var sessionStates: [UUID: DeviceSessionState] = [:]
    var heartbeatTick: Int = 0
    var lastCycleCompletedAt: Date?
    var lastSweepDurationSeconds: TimeInterval?
    var networkMetadataByDeviceID: [UUID: NetworkMetadata] = [:]
    var healthyDeviceCount: Int = 0
    var warningDeviceCount: Int = 0
    var failingDeviceCount: Int = 0

    private let persistence: AppPersistence
    private let monitorEngine: MonitorEngine
    private let networkMetadataService: NetworkMetadataService
    private let csvImporter = CSVDeviceImporter()
    private var hasLoaded = false

    init(
        persistence: AppPersistence = AppPersistence(),
        monitorEngine: MonitorEngine = MonitorEngine(),
        networkMetadataService: NetworkMetadataService = NetworkMetadataService()
    ) {
        self.persistence = persistence
        self.monitorEngine = monitorEngine
        self.networkMetadataService = networkMetadataService
    }

    func loadIfNeeded() async {
        guard !hasLoaded else {
            return
        }

        hasLoaded = true

        do {
            let persistedState = try await persistence.load()
            devices = persistedState.devices
            settings = persistedState.settings
            sessionStates = Dictionary(uniqueKeysWithValues: devices.map { ($0.id, DeviceSessionState(deviceID: $0.id)) })
            recalculateSummaryCounts()
            await restartMonitoring(resetSession: true)
            HomePulseLog.app.info("Loaded \(self.devices.count, privacy: .public) persisted devices.")
        } catch {
            HomePulseLog.app.error("Failed to load persisted state: \(String(describing: error), privacy: .public)")
            devices = []
            settings = MonitorSettings()
            sessionStates = [:]
            recalculateSummaryCounts()
        }
    }

    func deviceState(for device: DeviceRecord) -> DeviceSessionState {
        sessionStates[device.id] ?? DeviceSessionState(deviceID: device.id)
    }

    func importDevices(from data: Data) throws -> [DeviceRecord] {
        try csvImporter.importDevices(from: data)
    }

    func applyImportedDevices(_ newDevices: [DeviceRecord]) async {
        devices = newDevices
        sessionStates = Dictionary(uniqueKeysWithValues: newDevices.map { ($0.id, DeviceSessionState(deviceID: $0.id)) })
        networkMetadataByDeviceID = [:]
        lastCycleCompletedAt = nil
        lastSweepDurationSeconds = nil
        heartbeatTick = 0
        recalculateSummaryCounts()
        await networkMetadataService.invalidateAll()
        await persist()
        await restartMonitoring(resetSession: true)
    }

    func saveDevice(_ device: DeviceRecord) async {
        let previousDevice = devices.first(where: { $0.id == device.id })

        if let index = devices.firstIndex(where: { $0.id == device.id }) {
            devices[index] = device
        } else {
            devices.append(device)
        }

        networkMetadataByDeviceID[device.id] = nil
        await persist()
        if previousDevice?.ipAddress == device.ipAddress, previousDevice != nil {
            recalculateSummaryCounts()
            return
        }

        await restartMonitoring(resetSession: false)
    }

    func deleteDevice(id: UUID) async {
        devices.removeAll { $0.id == id }
        sessionStates[id] = nil
        networkMetadataByDeviceID[id] = nil
        recalculateSummaryCounts()
        await persist()
        await restartMonitoring(resetSession: false)
    }

    func clearAllDevices() async {
        devices = []
        sessionStates = [:]
        heartbeatTick = 0
        lastCycleCompletedAt = nil
        lastSweepDurationSeconds = nil
        networkMetadataByDeviceID = [:]
        recalculateSummaryCounts()
        await networkMetadataService.invalidateAll()
        await persist()
        await monitorEngine.stop()
    }

    func clearMonitoringSession() async {
        sessionStates = Dictionary(uniqueKeysWithValues: devices.map { ($0.id, DeviceSessionState(deviceID: $0.id)) })
        heartbeatTick = 0
        lastCycleCompletedAt = nil
        lastSweepDurationSeconds = nil
        recalculateSummaryCounts()
        await restartMonitoring(resetSession: true)
    }

    func updatePingInterval(_ seconds: Int) async {
        settings = MonitorSettings(pingIntervalSeconds: seconds)
        await persist()
        await restartMonitoring(resetSession: false)
    }

    func loadNetworkMetadata(for device: DeviceRecord) async {
        guard networkMetadataByDeviceID[device.id] == nil else {
            return
        }

        let metadata = await networkMetadataService.metadata(for: device.ipAddress)
        networkMetadataByDeviceID[device.id] = metadata
    }

    private func persist() async {
        do {
            try await persistence.save(devices: devices, settings: settings)
        } catch {
            HomePulseLog.app.error("Failed to save state: \(String(describing: error), privacy: .public)")
        }
    }

    private func restartMonitoring(resetSession: Bool) async {
        await monitorEngine.stop()

        guard !devices.isEmpty else {
            sessionStates = [:]
            lastCycleCompletedAt = nil
            lastSweepDurationSeconds = nil
            heartbeatTick = 0
            recalculateSummaryCounts()
            return
        }

        let seedStates: [UUID: DeviceSessionState]
        if resetSession {
            seedStates = [:]
        } else {
            seedStates = Dictionary(uniqueKeysWithValues: devices.map { device in
                (device.id, sessionStates[device.id] ?? DeviceSessionState(deviceID: device.id))
            })
        }

        sessionStates = Dictionary(uniqueKeysWithValues: devices.map { device in
            (device.id, seedStates[device.id] ?? DeviceSessionState(deviceID: device.id))
        })

        let currentDevices = devices
        let currentSettings = settings
        await monitorEngine.startMonitoring(
            devices: currentDevices,
            settings: currentSettings,
            seedStates: seedStates
        ) { states, metrics in
            self.sessionStates = states
            self.lastCycleCompletedAt = metrics.completedAt
            self.lastSweepDurationSeconds = metrics.durationSeconds
            self.heartbeatTick = metrics.cycle
            self.recalculateSummaryCounts()
        }
    }

    private func recalculateSummaryCounts() {
        healthyDeviceCount = 0
        warningDeviceCount = 0
        failingDeviceCount = 0

        for device in devices {
            switch deviceState(for: device).visualStatus {
            case .idle:
                break
            case .healthy:
                healthyDeviceCount += 1
            case .warning:
                warningDeviceCount += 1
            case .failing:
                failingDeviceCount += 1
            }
        }
    }
}
