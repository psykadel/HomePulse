import Foundation

actor AppPersistence {
    struct PersistedState: Codable, Equatable {
        var devices: [DeviceRecord]
        var settings: MonitorSettings
    }

    private let fileURL: URL
    private let fileManager: FileManager

    init(fileManager: FileManager = .default, baseDirectory: URL? = nil) {
        self.fileManager = fileManager
        if let baseDirectory {
            self.fileURL = baseDirectory.appendingPathComponent("HomePulseState.json")
        } else {
            let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            let directory = appSupport.appendingPathComponent(HomePulseAppInfo.appName, isDirectory: true)
            self.fileURL = directory.appendingPathComponent("state.json")
        }
    }

    func load() throws -> PersistedState {
        guard fileManager.fileExists(atPath: fileURL.path) else {
            return PersistedState(devices: [], settings: MonitorSettings())
        }

        let data = try Data(contentsOf: fileURL)
        let decoder = JSONDecoder()
        return try decoder.decode(PersistedState.self, from: data)
    }

    func save(devices: [DeviceRecord], settings: MonitorSettings) throws {
        let directory = fileURL.deletingLastPathComponent()
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(PersistedState(devices: devices, settings: settings))
        try data.write(to: fileURL, options: .atomic)
    }
}
