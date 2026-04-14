import XCTest
@testable import HomePulse

final class CSVDeviceImporterTests: XCTestCase {
    func testImporterAcceptsCaseInsensitiveHeaders() throws {
        let csv = """
        Name,IP Address
        Living Room TV,192.168.1.45
        Kitchen Speaker,192.168.1.63
        """

        let devices = try CSVDeviceImporter().importDevices(from: csv)

        XCTAssertEqual(devices.count, 2)
        XCTAssertEqual(devices[0].name, "Living Room TV")
        XCTAssertEqual(devices[1].ipAddress, "192.168.1.63")
    }

    func testImporterRejectsInvalidRows() {
        let csv = """
        name,ip
        Lamp,
        Office Hub,not-an-ip
        Office Hub,192.168.1.8
        Backup Hub,192.168.1.8
        """

        XCTAssertThrowsError(try CSVDeviceImporter().importDevices(from: csv)) { error in
            guard case let CSVDeviceImportError.invalidRows(errors) = error else {
                return XCTFail("Unexpected error: \(error)")
            }

            XCTAssertEqual(errors.count, 3)
        }
    }

    func testImporterAcceptsTwoColumnCSVWithoutHeaderRow() throws {
        let csv = """
        Apple TV Basement,192.168.1.100
        Apple TV Living Room,192.168.1.101
        """

        let devices = try CSVDeviceImporter().importDevices(from: csv)

        XCTAssertEqual(devices.count, 2)
        XCTAssertEqual(devices[0].name, "Apple TV Basement")
        XCTAssertEqual(devices[0].ipAddress, "192.168.1.100")
    }

    func testImporterStripsUTF8BOMFromHeaderRow() throws {
        let csv = """
        \u{FEFF}Name,IP Address
        Office Hub,192.168.1.12
        """

        let devices = try CSVDeviceImporter().importDevices(from: csv)

        XCTAssertEqual(devices.count, 1)
        XCTAssertEqual(devices[0].name, "Office Hub")
    }

    func testImporterAcceptsCRLFLineEndingsWithoutHeaderRow() throws {
        let csv = "\u{FEFF}Apple TV Basement,192.168.1.100\r\nApple TV Living Room,192.168.1.101\r\nApple TV Loft,192.168.1.102\r\n"

        let devices = try CSVDeviceImporter().importDevices(from: csv)

        XCTAssertEqual(devices.count, 3)
        XCTAssertEqual(devices[0].name, "Apple TV Basement")
        XCTAssertEqual(devices[0].ipAddress, "192.168.1.100")
        XCTAssertEqual(devices[1].name, "Apple TV Living Room")
        XCTAssertEqual(devices[1].ipAddress, "192.168.1.101")
    }
}
