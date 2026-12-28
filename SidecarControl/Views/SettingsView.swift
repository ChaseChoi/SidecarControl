//
//  SettingsView.swift
//  SidecarControl
//
//  Created by Chase Choi on 2026/12/27.
//

import SwiftUI

struct SettingsView: View {
    @Bindable var headlessDisplay: HeadlessDisplayModel
    @Bindable var deviceList: DeviceListModel

    var body: some View {
        Form {
            Section {
                Toggle("Auto Connect", isOn: $deviceList.isAutoConnectEnabled)
                Picker("Device", selection: $deviceList.autoConnectDeviceName) {
                    Text("None").tag("")
                    ForEach(deviceChoices, id: \.self) { name in
                        Text(name).tag(name)
                    }
                }
                .disabled(!deviceList.isAutoConnectEnabled)
                Picker("Connect Via", selection: $deviceList.autoConnectTransport) {
                    ForEach(SidecarTransport.allCases, id: \.self) { transport in
                        Text(transport.title).tag(transport)
                    }
                }
                .disabled(!deviceList.isAutoConnectEnabled)
            } footer: {
                Text(
                    "When your Mac starts without a monitor, turns on the virtual screen and connects the selected device using the chosen connection type automatically. Does nothing while a monitor is attached. Wired requires the cable to stay attached; Auto Connect retries for a short time so you can plug it in after launch."
                )
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            }

            Section {
                HeadlessDisplayStatusRow(status: headlessDisplay.status, errorMessage: headlessDisplay.lastError)
            } footer: {
                Text(
                    "Holds a virtual display so Screen Sharing and Sidecar always have a framebuffer while no real monitor is attached. Stays idle while a monitor is plugged in."
                )
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            }

            Section {
                Picker("Resolution", selection: $headlessDisplay.configuration.resolution) {
                    ForEach(resolutions) { resolution in
                        Text(resolution.title).tag(resolution)
                    }
                }
                Toggle("HiDPI (Retina)", isOn: $headlessDisplay.configuration.isHiDPI)
            } footer: {
                Text("Changes apply immediately. HiDPI doubles the virtual framebuffer size.")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .formStyle(.grouped)
        .frame(width: 420)
    }

    private var deviceChoices: [String] {
        var names: [String] = []
        for name in deviceList.devices.map(\.name) + [deviceList.autoConnectDeviceName]
        where !name.isEmpty && !names.contains(where: { SidecarDevice.namesMatch($0, name) }) {
            names.append(name)
        }
        return names
    }

    private var resolutions: [VirtualDisplayResolution] {
        let selected = headlessDisplay.configuration.resolution
        if VirtualDisplayResolution.presets.contains(selected) {
            return VirtualDisplayResolution.presets
        }
        return VirtualDisplayResolution.presets + [selected]
    }
}

private struct HeadlessDisplayStatusRow: View {
    let status: HeadlessDisplayStatus
    let errorMessage: String?

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: symbolName)
                .foregroundStyle(tint)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                if status == .failed, let errorMessage {
                    Text(errorMessage)
                        .font(.callout)
                        .foregroundStyle(.red)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer()
        }
    }

    private var title: LocalizedStringResource {
        switch status {
        case .active:
            "Active — no monitor attached"
        case .idle:
            "Idle — monitor attached"
        case .failed:
            "Failed to create the virtual display"
        }
    }

    private var symbolName: String {
        switch status {
        case .active:
            "checkmark.circle.fill"
        case .idle:
            "pause.circle"
        case .failed:
            "exclamationmark.triangle.fill"
        }
    }

    private var tint: Color {
        switch status {
        case .active:
            .green
        case .idle:
            .secondary
        case .failed:
            .yellow
        }
    }
}

#Preview {
    SettingsView(
        headlessDisplay: HeadlessDisplayModel(startsObservingDisplays: false),
        deviceList: DeviceListModel()
    )
}
