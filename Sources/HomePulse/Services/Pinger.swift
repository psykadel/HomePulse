import Foundation

struct PingExecutionResult: Equatable, Sendable {
    let success: Bool
    let roundTripMilliseconds: Double?
    let failureReason: String?

    static func success(roundTripMilliseconds: Double?) -> PingExecutionResult {
        PingExecutionResult(success: true, roundTripMilliseconds: roundTripMilliseconds, failureReason: nil)
    }

    static func failure(_ message: String?) -> PingExecutionResult {
        PingExecutionResult(success: false, roundTripMilliseconds: nil, failureReason: message)
    }
}

protocol Pinger: Sendable {
    func ping(ipAddress: String, timeoutSeconds: Int) async -> PingExecutionResult
}

protocol MonitorClock: Sendable {
    func sleep(for duration: Duration) async throws
}

struct SystemMonitorClock: MonitorClock {
    func sleep(for duration: Duration) async throws {
        try await Task.sleep(for: duration)
    }
}
