import SwiftUI

private struct DeviceDraft: Equatable {
    var id = UUID()
    var name = ""
    var ipAddress = ""

    init() {}

    init(device: DeviceRecord) {
        id = device.id
        name = device.name
        ipAddress = device.ipAddress
    }

    var isValid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && DeviceRecord.isValidIPAddress(ipAddress)
    }

    var deviceRecord: DeviceRecord {
        DeviceRecord(id: id, name: name, ipAddress: ipAddress)
    }
}

struct ManageDevicesSheet: View {
    let devices: [DeviceRecord]
    let onSave: (DeviceRecord) -> Void
    let onDelete: (UUID) -> Void
    let onClearAll: () -> Void
    let onDismiss: () -> Void

    @State private var selection: UUID?
    @State private var draft = DeviceDraft()
    @State private var showClearAllConfirmation = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Devices")
                        .font(.system(size: 24, weight: .semibold, design: .rounded))
                    Text("Add, edit, or remove monitored devices.")
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button("Done") {
                    onDismiss()
                }
                .keyboardShortcut(.defaultAction)
            }
            .padding(.horizontal, 24)
            .padding(.top, 22)
            .padding(.bottom, 18)

            Divider()

            HStack(spacing: 0) {
                deviceList
                    .frame(minWidth: 300, maxWidth: 340)

                Divider()

                editor
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(minWidth: 820, minHeight: 500)
        .background(.regularMaterial)
    }

    private var deviceList: some View {
        VStack(spacing: 0) {
            List(selection: $selection) {
                ForEach(devices) { device in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(device.name)
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .lineLimit(1)
                        Text(device.ipAddress)
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    .tag(device.id)
                }
            }
            .listStyle(.sidebar)
            .onChange(of: selection) { _, newSelection in
                guard let newSelection, let device = devices.first(where: { $0.id == newSelection }) else {
                    return
                }
                draft = DeviceDraft(device: device)
            }

            HStack {
                Button {
                    selection = nil
                    draft = DeviceDraft()
                } label: {
                    Label("New", systemImage: "plus")
                }

                Spacer()

                Button(role: .destructive) {
                    showClearAllConfirmation = true
                } label: {
                    Label("Clear All", systemImage: "trash")
                }
                .disabled(devices.isEmpty)
            }
            .padding(16)
        }
        .alert("Clear all devices?", isPresented: $showClearAllConfirmation) {
            Button("Cancel", role: .cancel) {}
            Button("Clear All", role: .destructive) {
                onClearAll()
                selection = nil
                draft = DeviceDraft()
            }
        } message: {
            Text("This removes the full device list and resets the current monitoring session.")
        }
    }

    private var editor: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(selection == nil ? "Add Device" : "Edit Device")
                .font(.system(size: 18, weight: .semibold, design: .rounded))

            VStack(alignment: .leading, spacing: 12) {
                Text("Name")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)
                TextField("Living Room TV", text: $draft.name)
                    .textFieldStyle(.roundedBorder)

                Text("IP Address")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)
                TextField("192.168.1.45", text: $draft.ipAddress)
                    .textFieldStyle(.roundedBorder)
            }

            Text(draft.isValid ? "Ready to save." : "Enter a device name and a valid IP address.")
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle(draft.isValid ? Color.secondary : Color.orange)

            HStack {
                Button("Save Device") {
                    onSave(draft.deviceRecord)
                    selection = draft.id
                }
                .buttonStyle(.borderedProminent)
                .disabled(!draft.isValid)

                if selection != nil {
                    Button("Delete", role: .destructive) {
                        let currentID = draft.id
                        onDelete(currentID)
                        selection = nil
                        draft = DeviceDraft()
                    }
                    .buttonStyle(.bordered)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(24)
    }
}
