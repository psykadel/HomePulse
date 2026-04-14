import XCTest
@testable import HomePulse

private actor TestPinger: Pinger {
    private var responses: [String: [PingExecutionResult]]

    init(responses: [String: [PingExecutionResult]]) {
        self.responses = responses
    }

    func ping(ipAddress: String, timeoutSeconds: Int) async -> PingExecutionResult {
        var queue = responses[ipAddress, default: [.success(roundTripMilliseconds: 3)]]
        let result = queue.isEmpty ? .success(roundTripMilliseconds: 3) : queue.removeFirst()
        responses[ipAddress] = queue
        return result
    }
}

private actor TestClock: MonitorClock {
    private(set) var durations: [Duration] = []

    func sleep(for duration: Duration) async throws {
        durations.append(duration)
        throw CancellationError()
    }
}

final class MonitorEngineTests: XCTestCase {
    @MainActor
    func testEngineSleepsForRemainingCadenceAfterCycle() async {
        let device = DeviceRecord(name: "Bridge", ipAddress: "192.168.1.10")
        let pinger = TestPinger(responses: [
            device.ipAddress: [.success(roundTripMilliseconds: 4.2)]
        ])
        let clock = TestClock()
        let engine = MonitorEngine(pinger: pinger, clock: clock, timeoutSeconds: 1, maxConcurrentPings: 2)

        await engine.startMonitoring(
            devices: [device],
            settings: MonitorSettings(pingIntervalSeconds: 5),
            seedStates: [:]
        ) { _, _ in }

        try? await Task.sleep(for: .milliseconds(100))
        let durations = await clock.durations

        XCTAssertEqual(durations.count, 1)
        XCTAssertGreaterThanOrEqual(durations[0].components.seconds, 4)

        await engine.stop()
    }

    @MainActor
    func testEngineEscalatesToFailingAfterThirdConsecutiveFailure() async {
        let device = DeviceRecord(name: "Speaker", ipAddress: "192.168.1.18")
        let pinger = TestPinger(responses: [
            device.ipAddress: [.failure("timeout")]
        ])
        let clock = ImmediateCancelClock()
        let engine = MonitorEngine(pinger: pinger, clock: clock, timeoutSeconds: 1, maxConcurrentPings: 1)
        let expectation = expectation(description: "update received")

        var failingState: DeviceSessionState?
        var seedState = DeviceSessionState(deviceID: device.id)
        seedState.observedPings = HomePulseAppInfo.warmupPingCount
        seedState.record(result: .failure("timeout"), at: Date())
        seedState.record(result: .failure("timeout"), at: Date())

        await engine.startMonitoring(
            devices: [device],
            settings: MonitorSettings(pingIntervalSeconds: 5),
            seedStates: [device.id: seedState]
        ) { states, _ in
            failingState = states[device.id]
            expectation.fulfill()
        }

        await fulfillment(of: [expectation], timeout: 2)
        XCTAssertEqual(failingState?.visualStatus, .failing)
        await engine.stop()
    }

    @MainActor
    func testEngineCarriesForwardSeedStatesForRecoveredWarning() async {
        let device = DeviceRecord(name: "Speaker", ipAddress: "192.168.1.18")
        let pinger = TestPinger(responses: [
            device.ipAddress: [.success(roundTripMilliseconds: 6.1)]
        ])

        let expectation = expectation(description: "update received")
        let clock = ImmediateCancelClock()
        let engine = MonitorEngine(pinger: pinger, clock: clock, timeoutSeconds: 1, maxConcurrentPings: 1)

        var recoveredState: DeviceSessionState?
        var seedState = DeviceSessionState(deviceID: device.id)
        seedState.observedPings = HomePulseAppInfo.warmupPingCount
        seedState.record(result: .failure("timeout"), at: Date())

        await engine.startMonitoring(
            devices: [device],
            settings: MonitorSettings(pingIntervalSeconds: 5),
            seedStates: [device.id: seedState]
        ) { states, _ in
            recoveredState = states[device.id]
            expectation.fulfill()
        }

        await fulfillment(of: [expectation], timeout: 2)
        XCTAssertEqual(recoveredState?.visualStatus, .warning)
        XCTAssertEqual(recoveredState?.consecutiveFailures, 0)
        await engine.stop()
    }
}

private actor ImmediateCancelClock: MonitorClock {
    func sleep(for duration: Duration) async throws {
        throw CancellationError()
    }
}
