//
//  DeviceListModel.swift
//  SidecarControl
//
//  Created by Chase Choi on 2026/12/27.
//

import Foundation
import Observation

enum DeviceConnectionState: Equatable, Sendable {
    case disconnected
    case connecting(SidecarTransport)
    /// The associated transport is `nil` when the connection was discovered
    /// from SidecarCore (for example after the app relaunches) rather than
    /// initiated by this session.
    case connected(SidecarTransport?)
    case disconnecting

    var isBusy: Bool {
        switch self {
        case .connecting, .disconnecting:
            true
        case .disconnected, .connected:
            false
        }
    }

    var isConnected: Bool {
        if case .connected = self {
            true
        } else {
            false
        }
    }
}

@Observable
final class DeviceListModel {
    private let client: any SidecarControlling

    private(set) var devices: [SidecarDevice] = []
    private(set) var connectionStates: [SidecarDevice.ID: DeviceConnectionState] = [:]
    private(set) var hasLoaded = false
    private(set) var isLoading = false
    var transport: SidecarTransport = .wireless
    var errorMessage: String?

    init(client: any SidecarControlling = SidecarClient()) {
        self.client = client
    }

    func connectionState(for device: SidecarDevice) -> DeviceConnectionState {
        connectionStates[device.id] ?? .disconnected
    }

    func loadDevices() async {
        guard !isLoading else { return }
        isLoading = true
        defer {
            isLoading = false
            hasLoaded = true
        }

        do {
            let devices = try await client.devices()
            let connectedDevices = try await client.connectedDevices()
            self.devices = devices
            reconcileConnectionStates(devices: devices, connectedDevices: connectedDevices)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func toggleConnection(for device: SidecarDevice) async {
        switch connectionState(for: device) {
        case .disconnected:
            await connect(to: device)
        case .connected:
            await disconnect(from: device)
        case .connecting, .disconnecting:
            break
        }
    }

    private func connect(to device: SidecarDevice) async {
        let transport = transport
        connectionStates[device.id] = .connecting(transport)

        do {
            try await client.connect(to: device, transport: transport)
            connectionStates[device.id] = .connected(transport)
        } catch {
            connectionStates.removeValue(forKey: device.id)
            errorMessage = error.localizedDescription
        }
    }

    private func disconnect(from device: SidecarDevice) async {
        let previousState = connectionState(for: device)
        connectionStates[device.id] = .disconnecting

        do {
            try await client.disconnect(from: device)
            connectionStates.removeValue(forKey: device.id)
        } catch {
            connectionStates[device.id] = previousState
            errorMessage = error.localizedDescription
        }
    }

    private func reconcileConnectionStates(devices: [SidecarDevice], connectedDevices: [SidecarDevice]) {
        let connectedIDs = Set(devices.filter { device in
            connectedDevices.contains { SidecarDevice.namesMatch($0.name, device.name) }
        }.map(\.id))

        var reconciled: [SidecarDevice.ID: DeviceConnectionState] = [:]
        for device in devices {
            let existingState = connectionStates[device.id]
            if let existingState, existingState.isBusy {
                reconciled[device.id] = existingState
            } else if connectedIDs.contains(device.id) {
                if case .connected(let transport) = existingState {
                    reconciled[device.id] = .connected(transport)
                } else {
                    reconciled[device.id] = .connected(nil)
                }
            }
        }
        connectionStates = reconciled
    }
}
