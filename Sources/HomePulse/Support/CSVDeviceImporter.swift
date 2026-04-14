import Foundation

enum CSVDeviceImportError: LocalizedError, Equatable {
    case unreadableFile
    case emptyFile
    case missingRequiredColumns
    case invalidRows([String])

    var errorDescription: String? {
        switch self {
        case .unreadableFile:
            return "The selected file could not be read as text."
        case .emptyFile:
            return "The CSV file is empty."
        case .missingRequiredColumns:
            return "The CSV file must include Name and IP Address columns, or use a two-column Name, IP Address format with no header row."
        case let .invalidRows(errors):
            return errors.joined(separator: "\n")
        }
    }
}

struct CSVDeviceImporter {
    private struct ColumnMapping {
        let nameIndex: Int
        let ipAddressIndex: Int
        let dataRows: ArraySlice<[String]>
        let startingLineNumber: Int
    }

    func importDevices(from data: Data) throws -> [DeviceRecord] {
        guard
            let text = String(data: data, encoding: .utf8)
                ?? String(data: data, encoding: .utf16)
                ?? String(data: data, encoding: .utf16LittleEndian)
                ?? String(data: data, encoding: .utf16BigEndian)
        else {
            throw CSVDeviceImportError.unreadableFile
        }

        return try importDevices(from: text)
    }

    func importDevices(from text: String) throws -> [DeviceRecord] {
        let rows = Self.parseCSVRows(text)
        guard !rows.isEmpty else {
            throw CSVDeviceImportError.emptyFile
        }

        let mapping = try columnMapping(for: rows)

        var devices: [DeviceRecord] = []
        var seenIPAddresses: Set<String> = []
        var errors: [String] = []

        for (offset, row) in mapping.dataRows.enumerated() {
            if row.allSatisfy({ Self.trimmed($0).isEmpty }) {
                continue
            }

            let lineNumber = mapping.startingLineNumber + offset
            let name = row.indices.contains(mapping.nameIndex) ? Self.trimmed(row[mapping.nameIndex]) : ""
            let ipAddress = row.indices.contains(mapping.ipAddressIndex) ? Self.trimmed(row[mapping.ipAddressIndex]) : ""

            if name.isEmpty {
                errors.append("Row \(lineNumber): device name is missing.")
                continue
            }

            if ipAddress.isEmpty {
                errors.append("Row \(lineNumber): IP address is missing.")
                continue
            }

            if !DeviceRecord.isValidIPAddress(ipAddress) {
                errors.append("Row \(lineNumber): \(ipAddress) is not a valid IP address.")
                continue
            }

            if !seenIPAddresses.insert(ipAddress).inserted {
                errors.append("Row \(lineNumber): duplicate IP address \(ipAddress).")
                continue
            }

            devices.append(DeviceRecord(name: name, ipAddress: ipAddress))
        }

        if !errors.isEmpty {
            throw CSVDeviceImportError.invalidRows(errors)
        }

        if devices.isEmpty {
            throw CSVDeviceImportError.emptyFile
        }

        return devices
    }

    private func columnMapping(for rows: [[String]]) throws -> ColumnMapping {
        guard let firstRow = rows.first else {
            throw CSVDeviceImportError.emptyFile
        }

        let trimmedFirstRow = firstRow.map(Self.trimmed)
        let normalizedHeader = trimmedFirstRow.map { Self.normalizedHeaderValue($0) }

        if
            let nameIndex = normalizedHeader.firstIndex(of: "name"),
            let ipAddressIndex = normalizedHeader.firstIndex(where: { $0 == "ip" || $0 == "ip address" })
        {
            return ColumnMapping(
                nameIndex: nameIndex,
                ipAddressIndex: ipAddressIndex,
                dataRows: rows.dropFirst(),
                startingLineNumber: 2
            )
        }

        if trimmedFirstRow.count >= 2 {
            return ColumnMapping(
                nameIndex: 0,
                ipAddressIndex: 1,
                dataRows: rows[...],
                startingLineNumber: 1
            )
        }

        throw CSVDeviceImportError.missingRequiredColumns
    }

    static func parseCSVRows(_ text: String) -> [[String]] {
        var rows: [[String]] = []
        var currentRow: [String] = []
        var currentField = ""
        var insideQuotes = false
        let characters = Array(text)
        var index = 0

        while index < characters.count {
            let character = characters[index]

            if character == "\"" {
                if insideQuotes, index + 1 < characters.count, characters[index + 1] == "\"" {
                    currentField.append("\"")
                    index += 1
                } else {
                    insideQuotes.toggle()
                }
            } else if character == ",", !insideQuotes {
                currentRow.append(currentField)
                currentField = ""
            } else if character.isNewline, !insideQuotes {
                currentRow.append(currentField)
                currentField = ""
                if !currentRow.isEmpty {
                    rows.append(currentRow)
                }
                currentRow = []
            } else {
                currentField.append(character)
            }

            index += 1
        }

        if !currentField.isEmpty || !currentRow.isEmpty {
            currentRow.append(currentField)
            rows.append(currentRow)
        }

        return rows
    }

    private static func trimmed(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "\u{FEFF}")))
    }

    private static func normalizedHeaderValue(_ value: String) -> String {
        trimmed(value).lowercased()
    }
}
