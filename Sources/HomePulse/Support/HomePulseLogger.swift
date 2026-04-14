import OSLog

enum HomePulseLog {
    static let app = Logger(subsystem: HomePulseAppInfo.bundleIdentifier, category: "app")
    static let monitor = Logger(subsystem: HomePulseAppInfo.bundleIdentifier, category: "monitor")
    static let network = Logger(subsystem: HomePulseAppInfo.bundleIdentifier, category: "network")
}
