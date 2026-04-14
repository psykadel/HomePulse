import XCTest
@testable import HomePulse

final class DeviceSessionStateTests: XCTestCase {
    func testStateTransitionsThroughIdleHealthyWarningAndFailing() {
        let deviceID = UUID()
        var state = DeviceSessionState(deviceID: deviceID)

        XCTAssertEqual(state.visualStatus, .idle)

        state.record(result: .success(roundTripMilliseconds: 4.8), at: Date())
        XCTAssertEqual(state.visualStatus, .idle)
        XCTAssertEqual(state.totalPings, 0)
        XCTAssertEqual(state.warmupPingsRemaining, 1)

        state.record(result: .success(roundTripMilliseconds: 5.0), at: Date())
        XCTAssertEqual(state.visualStatus, .idle)
        XCTAssertEqual(state.totalPings, 0)
        XCTAssertEqual(state.warmupPingsRemaining, 0)

        state.record(result: .success(roundTripMilliseconds: 4.8), at: Date())
        XCTAssertEqual(state.visualStatus, .healthy)
        XCTAssertEqual(state.successPercentage, 1)
        XCTAssertEqual(state.consecutiveSuccesses, 1)

        state.record(result: .failure("timeout"), at: Date())
        XCTAssertEqual(state.visualStatus, .warning)
        XCTAssertEqual(state.failedPings, 1)
        XCTAssertEqual(state.consecutiveSuccesses, 0)

        state.record(result: .failure("timeout"), at: Date())
        XCTAssertEqual(state.visualStatus, .warning)

        state.record(result: .failure("timeout"), at: Date())
        XCTAssertEqual(state.visualStatus, .failing)

        state.record(result: .success(roundTripMilliseconds: 7.1), at: Date())
        XCTAssertEqual(state.visualStatus, .warning)
        XCTAssertEqual(state.consecutiveFailures, 0)
        XCTAssertEqual(state.consecutiveSuccesses, 1)

        for _ in 0 ..< HomePulseAppInfo.recentPatternLimit {
            state.record(result: .success(roundTripMilliseconds: 5.2), at: Date())
        }

        XCTAssertEqual(state.visualStatus, .healthy)
        XCTAssertEqual(state.consecutiveSuccesses, HomePulseAppInfo.recentPatternLimit + 1)
    }

    func testRecentPatternIsTrimmedToConfiguredLimit() {
        let deviceID = UUID()
        var state = DeviceSessionState(deviceID: deviceID)

        for index in 0 ..< 30 {
            if index.isMultiple(of: 2) {
                state.record(result: .success(roundTripMilliseconds: 3.0), at: Date())
            } else {
                state.record(result: .failure("timeout"), at: Date())
            }
        }

        XCTAssertEqual(state.recentSamples.count, HomePulseAppInfo.recentPatternLimit)
    }

    func testPingRangeTracksLowestAndHighestSuccessfulPing() {
        let deviceID = UUID()
        var state = DeviceSessionState(deviceID: deviceID)

        state.record(result: .success(roundTripMilliseconds: 5.0), at: Date())
        state.record(result: .success(roundTripMilliseconds: 5.4), at: Date())
        state.record(result: .success(roundTripMilliseconds: 7.2), at: Date())
        state.record(result: .success(roundTripMilliseconds: 3.8), at: Date())
        state.record(result: .failure("timeout"), at: Date())
        state.record(result: .success(roundTripMilliseconds: 12.4), at: Date())

        XCTAssertEqual(state.minimumRoundTripMilliseconds, 3.8)
        XCTAssertEqual(state.maximumRoundTripMilliseconds, 12.4)
        XCTAssertEqual(state.pingRangeDescription, "3.8-12.4 ms")
    }

    func testWarmupPingsDoNotAffectFailuresOrPattern() {
        let deviceID = UUID()
        var state = DeviceSessionState(deviceID: deviceID)

        state.record(result: .failure("timeout"), at: Date())
        state.record(result: .failure("timeout"), at: Date())

        XCTAssertEqual(state.totalPings, 0)
        XCTAssertEqual(state.failedPings, 0)
        XCTAssertEqual(state.consecutiveFailures, 0)
        XCTAssertTrue(state.recentSamples.isEmpty)
        XCTAssertEqual(state.visualStatus, .idle)

        state.record(result: .failure("timeout"), at: Date())

        XCTAssertEqual(state.totalPings, 1)
        XCTAssertEqual(state.failedPings, 1)
        XCTAssertEqual(state.consecutiveFailures, 1)
        XCTAssertEqual(state.visualStatus, .warning)
    }
}
