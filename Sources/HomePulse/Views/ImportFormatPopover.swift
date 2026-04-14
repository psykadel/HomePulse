import SwiftUI

struct ImportFormatPopover: View {
    let onChooseFile: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Import Devices")
                    .font(.system(size: 18, weight: .semibold, design: .rounded))

                Text("HomePulse accepts either a header-based CSV or a simple two-column CSV.")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("Preferred format")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)
                    .textCase(.uppercase)

                codeSample("Name,IP Address\nLiving Room TV,192.168.1.45\nKitchen Speaker,192.168.1.63")
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("Also accepted")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)
                    .textCase(.uppercase)

                codeSample("Living Room TV,192.168.1.45\nKitchen Speaker,192.168.1.63")
            }

            Text("Each row must include a device name and a valid IP address. Importing replaces the current device list after confirmation.")
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack {
                Spacer()

                Button("Choose CSV File") {
                    onChooseFile()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(20)
        .frame(width: 360)
    }

    private func codeSample(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12, weight: .medium, design: .monospaced))
            .foregroundStyle(.primary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .textSelection(.enabled)
    }
}
