import Foundation
import Darwin

struct DeviceRecord: Codable, Hashable, Identifiable, Sendable {
    let id: UUID
    var name: String
    var ipAddress: String

    init(id: UUID = UUID(), name: String, ipAddress: String) {
        self.id = id
        self.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        self.ipAddress = ipAddress.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func isValidIPAddress(_ value: String) -> Bool {
        let candidate = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !candidate.isEmpty else {
            return false
        }

        var ipv4 = in_addr()
        var ipv6 = in6_addr()
        let ipv4Valid = candidate.withCString { inet_pton(AF_INET, $0, &ipv4) } == 1
        let ipv6Valid = candidate.withCString { inet_pton(AF_INET6, $0, &ipv6) } == 1
        return ipv4Valid || ipv6Valid
    }
}
