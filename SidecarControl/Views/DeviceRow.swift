//
//  DeviceRow.swift
//  SidecarControl
//
//  Created by Chase Choi on 2026/12/27.
//

import Foundation
import SwiftUI

struct DeviceRow: View {
    let device: SidecarDevice
    let state: DeviceConnectionState
    let onToggle: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(device.name)
                    .font(.headline)
                    .lineLimit(2)
                DeviceStatusLabel(state: state)
            }
            Spacer(minLength: 12)
            DeviceActionButton(state: state, action: onToggle)
        }
        .padding(.vertical, 6)
    }
}

struct DeviceStatusLabel: View {
    let state: DeviceConnectionState

    var body: some View {
        HStack(spacing: 4) {
            if state.isBusy {
                ProgressView()
                    .controlSize(.mini)
            } else if state.isConnected {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            }
            Text(state.status)
                .foregroundStyle(state.isConnected ? .primary : .secondary)
        }
        .font(.subheadline)
    }
}

struct DeviceActionButton: View {
    let state: DeviceConnectionState
    let action: () -> Void

    var body: some View {
        if state.isBusy {
            Button(title, action: action)
                .buttonStyle(.bordered)
                .disabled(true)
        } else if state.isConnected {
            Button("Disconnect", action: action)
                .buttonStyle(.bordered)
                .tint(.red)
        } else {
            Button("Connect", action: action)
                .buttonStyle(.borderedProminent)
        }
    }

    private var title: LocalizedStringKey {
        switch state {
        case .connecting:
            "Connecting…"
        case .disconnecting:
            "Disconnecting…"
        case .disconnected, .connected:
            ""
        }
    }
}

extension DeviceConnectionState {
    var status: LocalizedStringResource {
        switch self {
        case .disconnected:
            "Not Connected"
        case .connecting(.wireless):
            "Connecting via Wireless…"
        case .connecting(.wired):
            "Connecting via Wired…"
        case .connected(nil):
            "Connected"
        case .connected(.some(.wireless)):
            "Connected via Wireless"
        case .connected(.some(.wired)):
            "Connected via Wired"
        case .disconnecting:
            "Disconnecting…"
        }
    }
}

#Preview("States") {
    VStack(spacing: 0) {
        DeviceRow(device: SidecarDevice(name: "Chase's iPad"), state: .disconnected, onToggle: {})
        Divider()
        DeviceRow(device: SidecarDevice(name: "Chase's iPad"), state: .connecting(.wireless), onToggle: {})
        Divider()
        DeviceRow(device: SidecarDevice(name: "Chase's iPad"), state: .connected(.wired), onToggle: {})
        Divider()
        DeviceRow(device: SidecarDevice(name: "Chase's iPad"), state: .disconnecting, onToggle: {})
    }
    .padding()
    .frame(width: 440)
}
