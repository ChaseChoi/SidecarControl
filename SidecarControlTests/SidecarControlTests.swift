//
//  SidecarControlTests.swift
//  SidecarControlTests
//
//  Created by Chase Choi on 2026/12/27.
//

import Testing
@testable import SidecarControl

@MainActor
struct SidecarClientTests {
    private final class FakeBackend: SidecarCoreBackend {
        var names: [String] = []
        var connectedNames: [String] = []
        var connectCall: (name: String, transport: SidecarTransport)?
        var disconnectName: String?
        var errorToThrow: (any Error)?

        func deviceNames() throws -> [String] {
            if let errorToThrow {
                throw errorToThrow
            }
            return names
        }

        func connectedDeviceNames() throws -> [String] {
            if let errorToThrow {
                throw errorToThrow
            }
            return connectedNames
        }

        func connect(to deviceName: String, transport: SidecarTransport) async throws {
            if let errorToThrow {
                throw errorToThrow
            }
            connectCall = (deviceName, transport)
        }

        func disconnect(from deviceName: String) async throws {
            if let errorToThrow {
                throw errorToThrow
            }
            disconnectName = deviceName
        }
    }

    @Test
    func devicesMapsBackendNamesToDevices() async throws {
        let backend = FakeBackend()
        backend.names = ["Chase's iPad", "Chase's MacBook Pro"]
        let client = SidecarClient(backend: backend)

        let devices = try await client.devices()

        #expect(devices.map(\.name) == ["Chase's iPad", "Chase's MacBook Pro"])
        #expect(devices.map(\.id) == ["Chase's iPad", "Chase's MacBook Pro"])
    }

    @Test
    func connectedDevicesMapsBackendNamesToDevices() async throws {
        let backend = FakeBackend()
        backend.connectedNames = ["Chase's iPad"]
        let client = SidecarClient(backend: backend)

        let devices = try await client.connectedDevices()

        #expect(devices.map(\.name) == ["Chase's iPad"])
    }

    @Test
    func connectForwardsDeviceNameAndTransport() async throws {
        let backend = FakeBackend()
        let client = SidecarClient(backend: backend)

        try await client.connect(to: SidecarDevice(name: "Chase's iPad"), transport: .wired)

        #expect(backend.connectCall?.name == "Chase's iPad")
        #expect(backend.connectCall?.transport == .wired)
    }

    @Test
    func disconnectForwardsDeviceName() async throws {
        let backend = FakeBackend()
        let client = SidecarClient(backend: backend)

        try await client.disconnect(from: SidecarDevice(name: "Chase's iPad"))

        #expect(backend.disconnectName == "Chase's iPad")
    }

    @Test
    func devicesPropagatesBackendError() async {
        let backend = FakeBackend()
        backend.errorToThrow = SidecarError.frameworkUnavailable
        let client = SidecarClient(backend: backend)

        do {
            _ = try await client.devices()
            Issue.record("Expected frameworkUnavailable error.")
        } catch SidecarError.frameworkUnavailable {
            // Expected.
        } catch {
            Issue.record("Unexpected error: \(error)")
        }
    }

    @Test
    func connectPropagatesBackendError() async {
        let backend = FakeBackend()
        backend.errorToThrow = SidecarError.deviceNotFound("Missing iPad")
        let client = SidecarClient(backend: backend)

        do {
            try await client.connect(to: SidecarDevice(name: "Missing iPad"), transport: .wireless)
            Issue.record("Expected deviceNotFound error.")
        } catch SidecarError.deviceNotFound(let name) {
            #expect(name == "Missing iPad")
        } catch {
            Issue.record("Unexpected error: \(error)")
        }
    }
}

nonisolated struct SidecarDeviceTests {
    @Test
    func namesMatchIgnoresCaseAndTypographicApostrophes() {
        #expect(SidecarDevice.namesMatch("Chase's iPad", "chase's ipad"))
        #expect(SidecarDevice.namesMatch("Chase's iPad", "Chase‘s iPad"))
        #expect(SidecarDevice.namesMatch("Chase's iPad", "Chase’s iPad"))
        #expect(!SidecarDevice.namesMatch("Chase's iPad", "Chase's iPad Air"))
    }
}
