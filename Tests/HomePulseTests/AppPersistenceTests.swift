import XCTest
@testable import HomePulse

final class AppPersistenceTests: XCTestCase {
    func testPersistenceRoundTrip() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let persistence = AppPersistence(baseDirectory: directory)

        let devices = [
            DeviceRecord(name: "Garage Hub", ipAddress: "192.168.1.20"),
            DeviceRecord(name: "Kitchen Display", ipAddress: "192.168.1.24")
        ]
        let settings = MonitorSettings(pingIntervalSeconds: 8)

        try await persistence.save(devices: devices, settings: settings)
        let restored = try await persistence.load()

        XCTAssertEqual(restored.devices, devices)
        XCTAssertEqual(restored.settings, settings)
    }
}
