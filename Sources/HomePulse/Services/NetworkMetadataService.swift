@preconcurrency import Foundation
import Darwin

struct NetworkMetadata: Equatable, Sendable {
    var reverseDNSName: String?
    var macAddress: String?
}

actor NetworkMetadataService {
    private var cache: [String: NetworkMetadata] = [:]

    func metadata(for ipAddress: String) async -> NetworkMetadata {
        if let cached = cache[ipAddress] {
            return cached
        }

        let metadata = NetworkMetadata(
            reverseDNSName: Self.resolveReverseDNS(for: ipAddress),
            macAddress: await Self.resolveMACAddress(for: ipAddress)
        )
        cache[ipAddress] = metadata
        return metadata
    }

    func invalidateAll() {
        cache.removeAll()
    }

    private static func resolveReverseDNS(for ipAddress: String) -> String? {
        if let hostname = resolveIPv4Hostname(for: ipAddress) {
            return hostname
        }

        if let hostname = resolveIPv6Hostname(for: ipAddress) {
            return hostname
        }

        return nil
    }

    private static func resolveIPv4Hostname(for ipAddress: String) -> String? {
        var socketAddress = sockaddr_in()
        socketAddress.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        socketAddress.sin_family = sa_family_t(AF_INET)

        let converted = ipAddress.withCString { inet_pton(AF_INET, $0, &socketAddress.sin_addr) }
        guard converted == 1 else {
            return nil
        }

        var hostBuffer = [CChar](repeating: 0, count: Int(NI_MAXHOST))
        let socketLength = socklen_t(socketAddress.sin_len)
        let result = withUnsafePointer(to: &socketAddress) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockaddrPointer in
                getnameinfo(
                    sockaddrPointer,
                    socketLength,
                    &hostBuffer,
                    socklen_t(hostBuffer.count),
                    nil,
                    0,
                    NI_NAMEREQD
                )
            }
        }

        guard result == 0 else {
            return nil
        }

        let hostname = string(from: hostBuffer)
        return hostname == ipAddress ? nil : hostname
    }

    private static func resolveIPv6Hostname(for ipAddress: String) -> String? {
        var socketAddress = sockaddr_in6()
        socketAddress.sin6_len = UInt8(MemoryLayout<sockaddr_in6>.size)
        socketAddress.sin6_family = sa_family_t(AF_INET6)

        let converted = ipAddress.withCString { inet_pton(AF_INET6, $0, &socketAddress.sin6_addr) }
        guard converted == 1 else {
            return nil
        }

        var hostBuffer = [CChar](repeating: 0, count: Int(NI_MAXHOST))
        let socketLength = socklen_t(socketAddress.sin6_len)
        let result = withUnsafePointer(to: &socketAddress) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockaddrPointer in
                getnameinfo(
                    sockaddrPointer,
                    socketLength,
                    &hostBuffer,
                    socklen_t(hostBuffer.count),
                    nil,
                    0,
                    NI_NAMEREQD
                )
            }
        }

        guard result == 0 else {
            return nil
        }

        let hostname = string(from: hostBuffer)
        return hostname == ipAddress ? nil : hostname
    }

    private static func resolveMACAddress(for ipAddress: String) async -> String? {
        await withCheckedContinuation { continuation in
            let process = Process()
            let outputPipe = Pipe()
            let errorPipe = Pipe()

            process.executableURL = URL(fileURLWithPath: "/usr/sbin/arp")
            process.arguments = ["-n", ipAddress]
            process.standardOutput = outputPipe
            process.standardError = errorPipe
            process.terminationHandler = { _ in
                let outputData = outputPipe.fileHandleForReading.readDataToEndOfFile()
                let errorData = errorPipe.fileHandleForReading.readDataToEndOfFile()
                let output = String(decoding: outputData + errorData, as: UTF8.self)
                continuation.resume(returning: Self.extractMACAddress(from: output))
            }

            do {
                try process.run()
            } catch {
                continuation.resume(returning: nil)
            }
        }
    }

    private static func extractMACAddress(from output: String) -> String? {
        let pattern = #"(([0-9a-fA-F]{1,2}:){5}[0-9a-fA-F]{1,2})"#
        guard
            let regex = try? NSRegularExpression(pattern: pattern),
            let match = regex.firstMatch(in: output, range: NSRange(output.startIndex..., in: output)),
            let range = Range(match.range(at: 1), in: output)
        else {
            return nil
        }

        return output[range].lowercased()
    }

    private static func string(from cString: [CChar]) -> String {
        let bytes = cString.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }
        return String(decoding: bytes, as: UTF8.self)
    }
}
