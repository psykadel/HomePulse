import Foundation

enum DeviceVisualStatus: String, Sendable {
    case idle
    case healthy
    case warning
    case failing
}

struct DeviceSessionState: Equatable, Sendable {
    let deviceID: DeviceRecord.ID
    var observedPings: Int = 0
    var totalPings: Int = 0
    var failedPings: Int = 0
    var consecutiveFailures: Int = 0
    var consecutiveSuccesses: Int = 0
    var hadSessionFailure: Bool = false
    var firstFailureAt: Date?
    var lastFailureAt: Date?
    var lastSuccessAt: Date?
    var lastRoundTripMilliseconds: Double?
    var minimumRoundTripMilliseconds: Double?
    var maximumRoundTripMilliseconds: Double?
    var lastFailureMessage: String?
    var recentSamples: [PingSample] = []

    init(deviceID: DeviceRecord.ID) {
        self.deviceID = deviceID
    }

    mutating func record(result: PingExecutionResult, at timestamp: Date) {
        observedPings += 1

        guard observedPings > HomePulseAppInfo.warmupPingCount else {
            return
        }

        totalPings += 1

        if result.success {
            consecutiveFailures = 0
            consecutiveSuccesses += 1
            lastSuccessAt = timestamp
            lastRoundTripMilliseconds = result.roundTripMilliseconds
            if let roundTripMilliseconds = result.roundTripMilliseconds {
                minimumRoundTripMilliseconds = min(minimumRoundTripMilliseconds ?? roundTripMilliseconds, roundTripMilliseconds)
                maximumRoundTripMilliseconds = max(maximumRoundTripMilliseconds ?? roundTripMilliseconds, roundTripMilliseconds)
            }
            lastFailureMessage = nil
        } else {
            failedPings += 1
            consecutiveFailures += 1
            consecutiveSuccesses = 0
            hadSessionFailure = true
            firstFailureAt = firstFailureAt ?? timestamp
            lastFailureAt = timestamp
            lastFailureMessage = result.failureReason
        }

        recentSamples.append(
            PingSample(
                timestamp: timestamp,
                success: result.success,
                roundTripMilliseconds: result.roundTripMilliseconds
            )
        )

        if recentSamples.count > HomePulseAppInfo.recentPatternLimit {
            recentSamples.removeFirst(recentSamples.count - HomePulseAppInfo.recentPatternLimit)
        }
    }

    var successCount: Int {
        totalPings - failedPings
    }

    var warmupPingsRemaining: Int {
        max(0, HomePulseAppInfo.warmupPingCount - observedPings)
    }

    var successPercentage: Double {
        guard totalPings > 0 else {
            return 0
        }

        return Double(successCount) / Double(totalPings)
    }

    var visualStatus: DeviceVisualStatus {
        guard totalPings > 0 else {
            return .idle
        }

        if consecutiveFailures >= HomePulseAppInfo.redFailureThreshold {
            return .failing
        }

        if recentSamples.contains(where: { !$0.success }) {
            return .warning
        }

        return .healthy
    }

    var pingRangeDescription: String {
        guard
            let minimumRoundTripMilliseconds,
            let maximumRoundTripMilliseconds
        else {
            return "Unavailable"
        }

        let minimumValue = minimumRoundTripMilliseconds.formatted(.number.precision(.fractionLength(1)))
        let maximumValue = maximumRoundTripMilliseconds.formatted(.number.precision(.fractionLength(1)))
        return "\(minimumValue)-\(maximumValue) ms"
    }

    var recentPatternSummary: String {
        guard !recentSamples.isEmpty else {
            return "No samples"
        }

        return recentSamples.map { $0.success ? "G" : "F" }
        .joined(separator: " ")
    }

    var recentSampleLines: [String] {
        recentSamples.map { sample in
            let timestamp = sample.timestamp.formatted(date: .abbreviated, time: .standard)
            let status = sample.success ? "Success" : "Failure"
            let roundTrip = sample.roundTripMilliseconds.map {
                "\($0.formatted(.number.precision(.fractionLength(1)))) ms"
            } ?? "Unavailable"
            return "\(timestamp) | \(status) | RTT \(roundTrip)"
        }
    }
}
