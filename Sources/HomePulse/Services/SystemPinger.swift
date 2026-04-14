@preconcurrency import Foundation

struct SystemPinger: Pinger {
    func ping(ipAddress: String, timeoutSeconds: Int) async -> PingExecutionResult {
        await withCheckedContinuation { continuation in
            let process = Process()
            let outputPipe = Pipe()
            let errorPipe = Pipe()

            process.executableURL = URL(fileURLWithPath: "/sbin/ping")
            process.arguments = [
                "-c", "1",
                "-t", String(timeoutSeconds),
                "-W", String(timeoutSeconds * 1000),
                ipAddress
            ]
            process.standardOutput = outputPipe
            process.standardError = errorPipe
            process.terminationHandler = { terminatedProcess in
                let outputData = outputPipe.fileHandleForReading.readDataToEndOfFile()
                let errorData = errorPipe.fileHandleForReading.readDataToEndOfFile()
                let output = String(decoding: outputData, as: UTF8.self)
                let errorOutput = String(decoding: errorData, as: UTF8.self)
                continuation.resume(returning: Self.parseResult(
                    statusCode: terminatedProcess.terminationStatus,
                    output: output,
                    errorOutput: errorOutput
                ))
            }

            do {
                try process.run()
            } catch {
                continuation.resume(returning: .failure(error.localizedDescription))
            }
        }
    }

    private static func parseResult(statusCode: Int32, output: String, errorOutput: String) -> PingExecutionResult {
        if statusCode == 0 {
            return .success(roundTripMilliseconds: Self.extractRoundTripTime(from: output))
        }

        let message = Self.extractFailureMessage(from: output, errorOutput: errorOutput)
        return .failure(message)
    }

    private static func extractRoundTripTime(from output: String) -> Double? {
        let pattern = #"time[=<]([0-9]+(?:\.[0-9]+)?)\s*ms"#
        guard
            let regex = try? NSRegularExpression(pattern: pattern),
            let match = regex.firstMatch(in: output, range: NSRange(output.startIndex..., in: output)),
            let range = Range(match.range(at: 1), in: output)
        else {
            return nil
        }

        return Double(output[range])
    }

    private static func extractFailureMessage(from output: String, errorOutput: String) -> String {
        let merged = "\(output)\n\(errorOutput)"
        let lines = merged
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        if let timeoutLine = lines.first(where: { $0.localizedCaseInsensitiveContains("timeout") }) {
            return timeoutLine
        }

        if let unreachableLine = lines.first(where: { $0.localizedCaseInsensitiveContains("unreachable") }) {
            return unreachableLine
        }

        if let resolutionLine = lines.first(where: { $0.localizedCaseInsensitiveContains("cannot resolve") }) {
            return resolutionLine
        }

        if let lastLine = lines.last {
            return lastLine
        }

        return "Ping failed"
    }
}
