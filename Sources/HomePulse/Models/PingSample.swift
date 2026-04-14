import Foundation

struct PingSample: Codable, Equatable, Sendable {
    let timestamp: Date
    let success: Bool
    let roundTripMilliseconds: Double?
}
