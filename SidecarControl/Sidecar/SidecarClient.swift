//
//  SidecarClient.swift
//  SidecarControl
//
//  Created by Chase Choi on 2026/12/27.
//

protocol SidecarControlling {
    func devices() async throws -> [SidecarDevice]
    func connectedDevices() async throws -> [SidecarDevice]
    func connect(to device: SidecarDevice, transport: SidecarTransport) async throws
    func disconnect(from device: SidecarDevice) async throws
}

protocol SidecarCoreBackend {
    func deviceNames() throws -> [String]
    func connectedDeviceNames() throws -> [String]
    func connect(to deviceName: String, transport: SidecarTransport) async throws
    func disconnect(from deviceName: String) async throws
}

struct SidecarClient: SidecarControlling {
    private let backend: any SidecarCoreBackend

    init(backend: any SidecarCoreBackend = SidecarCoreAdapter()) {
        self.backend = backend
    }

    func devices() async throws -> [SidecarDevice] {
        try backend.deviceNames().map(SidecarDevice.init(name:))
    }

    func connectedDevices() async throws -> [SidecarDevice] {
        try backend.connectedDeviceNames().map(SidecarDevice.init(name:))
    }

    func connect(to device: SidecarDevice, transport: SidecarTransport) async throws {
        try await backend.connect(to: device.name, transport: transport)
    }

    func disconnect(from device: SidecarDevice) async throws {
        try await backend.disconnect(from: device.name)
    }
}
