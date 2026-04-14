import Foundation

struct MonitorSettings: Codable, Equatable, Sendable {
    static let allowedIntervalRange = 1 ... 60

    var pingIntervalSeconds: Int

    init(pingIntervalSeconds: Int = 5) {
        self.pingIntervalSeconds = Self.clamp(pingIntervalSeconds)
    }

    static func clamp(_ value: Int) -> Int {
        min(max(value, allowedIntervalRange.lowerBound), allowedIntervalRange.upperBound)
    }
}
