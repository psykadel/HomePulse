import Foundation

actor MonitorEngine {
    struct CycleMetrics: Sendable {
        let cycle: Int
        let completedAt: Date
        let durationSeconds: TimeInterval
    }

    typealias UpdateHandler = @Sendable @MainActor ([UUID: DeviceSessionState], CycleMetrics) -> Void

    private let pinger: any Pinger
    private let clock: any MonitorClock
    private let timeoutSeconds: Int
    private let maxConcurrentPings: Int
    private var monitoringTask: Task<Void, Never>?
    private var sessionStates: [UUID: DeviceSessionState] = [:]

    init(
        pinger: any Pinger = SystemPinger(),
        clock: any MonitorClock = SystemMonitorClock(),
        timeoutSeconds: Int = HomePulseAppInfo.pingTimeoutSeconds,
        maxConcurrentPings: Int = HomePulseAppInfo.maxConcurrentPings
    ) {
        self.pinger = pinger
        self.clock = clock
        self.timeoutSeconds = timeoutSeconds
        self.maxConcurrentPings = maxConcurrentPings
    }

    func startMonitoring(
        devices: [DeviceRecord],
        settings: MonitorSettings,
        seedStates: [UUID: DeviceSessionState],
        onUpdate: @escaping UpdateHandler
    ) {
        monitoringTask?.cancel()
        sessionStates = Dictionary(uniqueKeysWithValues: devices.map { device in
            (device.id, seedStates[device.id] ?? DeviceSessionState(deviceID: device.id))
        })

        guard !devices.isEmpty else {
            monitoringTask = nil
            return
        }

        monitoringTask = Task { [clock, maxConcurrentPings, pinger, timeoutSeconds] in
            var cycle = 0

            while !Task.isCancelled {
                let cycleStartedAt = Date()
                let snapshot = await self.executeCycle(
                    devices: devices,
                    pinger: pinger,
                    timeoutSeconds: timeoutSeconds,
                    maxConcurrentPings: maxConcurrentPings
                )
                cycle += 1
                let completedAt = Date()
                let durationSeconds = completedAt.timeIntervalSince(cycleStartedAt)
                let metrics = CycleMetrics(cycle: cycle, completedAt: completedAt, durationSeconds: durationSeconds)
                await onUpdate(snapshot, metrics)

                let elapsedMilliseconds = Int((durationSeconds * 1_000).rounded())
                let intervalMilliseconds = settings.pingIntervalSeconds * 1_000
                let remainingMilliseconds = max(0, intervalMilliseconds - elapsedMilliseconds)
                guard remainingMilliseconds > 0 else {
                    continue
                }

                do {
                    try await clock.sleep(for: .milliseconds(remainingMilliseconds))
                } catch {
                    return
                }
            }
        }
    }

    func stop() {
        monitoringTask?.cancel()
        monitoringTask = nil
    }

    private func executeCycle(
        devices: [DeviceRecord],
        pinger: any Pinger,
        timeoutSeconds: Int,
        maxConcurrentPings: Int
    ) async -> [UUID: DeviceSessionState] {
        let timestamp = Date()
        var resultsByDeviceID: [UUID: PingExecutionResult] = [:]

        for batch in devices.chunked(into: maxConcurrentPings) {
            await withTaskGroup(of: (UUID, PingExecutionResult).self) { group in
                for device in batch {
                    group.addTask {
                        let result = await pinger.ping(ipAddress: device.ipAddress, timeoutSeconds: timeoutSeconds)
                        return (device.id, result)
                    }
                }

                for await (deviceID, result) in group {
                    resultsByDeviceID[deviceID] = result
                }
            }
        }

        for device in devices {
            var state = sessionStates[device.id] ?? DeviceSessionState(deviceID: device.id)
            if let result = resultsByDeviceID[device.id] {
                state.record(result: result, at: timestamp)
            }
            sessionStates[device.id] = state
        }

        HomePulseLog.monitor.debug("Completed monitor cycle for \(devices.count, privacy: .public) devices.")
        return sessionStates
    }
}

private extension Array {
    func chunked(into size: Int) -> [[Element]] {
        guard size > 0 else {
            return [self]
        }

        var chunks: [[Element]] = []
        chunks.reserveCapacity((count / size) + 1)

        var index = startIndex
        while index < endIndex {
            let nextIndex = self.index(index, offsetBy: size, limitedBy: endIndex) ?? endIndex
            chunks.append(Array(self[index ..< nextIndex]))
            index = nextIndex
        }

        return chunks
    }
}
