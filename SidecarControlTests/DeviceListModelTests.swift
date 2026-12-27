//
//  DeviceListModelTests.swift
//  SidecarControlTests
//
//  Created by Chase Choi on 2026/12/27.
//

import Testing
@testable import SidecarControl

@MainActor
struct DeviceListModelTests {
    private final class FakeClient: SidecarControlling {
        var devicesToReturn: [SidecarDevice] = []
        var connectedDevicesToReturn: [SidecarDevice] = []
        var errorToThrow: (any Error)?
        var holdsConnect = false
        var connectContinuation: CheckedContinuation<Void, any Error>?
        var connectCall: (device: SidecarDevice, transport: SidecarTransport)?
        var connectCount = 0
        var disconnectCall: SidecarDevice?

        func devices() async throws -> [SidecarDevice] {
            if let errorToThrow {
                throw errorToThrow
            }
            return devicesToReturn
        }

        func connectedDevices() async throws -> [SidecarDevice] {
            if let errorToThrow {
                throw errorToThrow
            }
            return connectedDevicesToReturn
        }

        func connect(to device: SidecarDevice, transport: SidecarTransport) async throws {
            connectCount += 1
            if holdsConnect {
                try await withCheckedThrowingContinuation { continuation in
                    connectContinuation = continuation
                }
            }
            if let errorToThrow {
                throw errorToThrow
            }
            connectCall = (device, transport)
        }

        func disconnect(from device: SidecarDevice) async throws {
            if let errorToThrow {
                throw errorToThrow
            }
            disconnectCall = device
        }
    }

    private let ipad = SidecarDevice(name: "Chase's iPad")

    @Test
    func loadDevicesPopulatesDevicesAndMarksLoaded() async {
        let client = FakeClient()
        client.devicesToReturn = [ipad, SidecarDevice(name: "Chase's MacBook Pro")]
        let model = DeviceListModel(client: client)

        #expect(!model.hasLoaded)

        await model.loadDevices()

        #expect(model.hasLoaded)
        #expect(!model.isLoading)
        #expect(model.devices.map(\.name) == ["Chase's iPad", "Chase's MacBook Pro"])
        #expect(model.errorMessage == nil)
    }

    @Test
    func loadDevicesFailurePublishesErrorMessage() async {
        let client = FakeClient()
        client.errorToThrow = SidecarError.frameworkUnavailable
        let model = DeviceListModel(client: client)

        await model.loadDevices()

        #expect(model.hasLoaded)
        #expect(model.devices.isEmpty)
        #expect(model.errorMessage == SidecarError.frameworkUnavailable.errorDescription)
    }

    @Test
    func toggleConnectionConnectsWithSelectedTransport() async {
        let client = FakeClient()
        client.devicesToReturn = [ipad]
        let model = DeviceListModel(client: client)
        await model.loadDevices()
        model.transport = .wired

        await model.toggleConnection(for: ipad)

        #expect(client.connectCall?.device == ipad)
        #expect(client.connectCall?.transport == .wired)
        #expect(model.connectionState(for: ipad) == .connected(.wired))
    }

    @Test
    func connectFailureResetsStateAndPublishesError() async {
        let client = FakeClient()
        client.devicesToReturn = [ipad]
        let model = DeviceListModel(client: client)
        await model.loadDevices()
        client.errorToThrow = SidecarError.deviceNotFound(ipad.name)

        await model.toggleConnection(for: ipad)

        #expect(model.connectionState(for: ipad) == .disconnected)
        #expect(model.errorMessage == SidecarError.deviceNotFound(ipad.name).errorDescription)
    }

    @Test
    func toggleConnectionDisconnectsWhenConnected() async {
        let client = FakeClient()
        client.devicesToReturn = [ipad]
        let model = DeviceListModel(client: client)
        await model.loadDevices()
        await model.toggleConnection(for: ipad)

        await model.toggleConnection(for: ipad)

        #expect(client.disconnectCall == ipad)
        #expect(model.connectionState(for: ipad) == .disconnected)
    }

    @Test
    func disconnectFailureRestoresConnectedState() async {
        let client = FakeClient()
        client.devicesToReturn = [ipad]
        let model = DeviceListModel(client: client)
        await model.loadDevices()
        await model.toggleConnection(for: ipad)
        client.errorToThrow = SidecarError.frameworkUnavailable

        await model.toggleConnection(for: ipad)

        #expect(model.connectionState(for: ipad) == .connected(.wireless))
        #expect(model.errorMessage == SidecarError.frameworkUnavailable.errorDescription)
    }

    @Test
    func toggleConnectionIsIgnoredWhileConnecting() async {
        let client = FakeClient()
        client.devicesToReturn = [ipad]
        client.holdsConnect = true
        let model = DeviceListModel(client: client)
        await model.loadDevices()

        let connectTask = Task {
            await model.toggleConnection(for: ipad)
        }
        while client.connectContinuation == nil {
            await Task.yield()
        }

        #expect(model.connectionState(for: ipad) == .connecting(.wireless))

        await model.toggleConnection(for: ipad)

        #expect(client.connectCount == 1)

        client.connectContinuation?.resume()
        client.connectContinuation = nil
        await connectTask.value

        #expect(model.connectionState(for: ipad) == .connected(.wireless))
    }

    @Test
    func loadDevicesMarksDevicesConnectedOutsideThisSession() async {
        let mac = SidecarDevice(name: "Chase's MacBook Pro")
        let client = FakeClient()
        client.devicesToReturn = [ipad, mac]
        client.connectedDevicesToReturn = [SidecarDevice(name: "chase's ipad")]
        let model = DeviceListModel(client: client)

        await model.loadDevices()

        #expect(model.connectionState(for: ipad) == .connected(nil))
        #expect(model.connectionState(for: mac) == .disconnected)
    }

    @Test
    func loadDevicesClearsStaleConnectedState() async {
        let client = FakeClient()
        client.devicesToReturn = [ipad]
        let model = DeviceListModel(client: client)
        await model.loadDevices()
        await model.toggleConnection(for: ipad)
        #expect(model.connectionState(for: ipad) == .connected(.wireless))

        await model.loadDevices()

        #expect(model.connectionState(for: ipad) == .disconnected)
    }

    @Test
    func loadDevicesPreservesKnownTransportForConnectedDevice() async {
        let client = FakeClient()
        client.devicesToReturn = [ipad]
        let model = DeviceListModel(client: client)
        await model.loadDevices()
        model.transport = .wired
        await model.toggleConnection(for: ipad)
        client.connectedDevicesToReturn = [ipad]

        await model.loadDevices()

        #expect(model.connectionState(for: ipad) == .connected(.wired))
    }

    @Test
    func loadDevicesPreservesInFlightConnection() async {
        let client = FakeClient()
        client.devicesToReturn = [ipad]
        client.holdsConnect = true
        let model = DeviceListModel(client: client)
        await model.loadDevices()

        let connectTask = Task {
            await model.toggleConnection(for: ipad)
        }
        while client.connectContinuation == nil {
            await Task.yield()
        }

        await model.loadDevices()
        #expect(model.connectionState(for: ipad) == .connecting(.wireless))

        client.connectContinuation?.resume()
        client.connectContinuation = nil
        await connectTask.value

        #expect(model.connectionState(for: ipad) == .connected(.wireless))
    }

    @Test
    func loadDevicesPrunesStatesForRemovedDevices() async {
        let client = FakeClient()
        client.devicesToReturn = [ipad]
        let model = DeviceListModel(client: client)
        await model.loadDevices()
        await model.toggleConnection(for: ipad)
        client.devicesToReturn = []

        await model.loadDevices()

        #expect(model.devices.isEmpty)
        #expect(model.connectionState(for: ipad) == .disconnected)
    }
}
