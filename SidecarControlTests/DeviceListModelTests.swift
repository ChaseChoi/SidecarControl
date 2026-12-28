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
        var devicesCallCount = 0
        var holdsDevices = false
        var devicesContinuation: CheckedContinuation<Void, Never>?

        func devices() async throws -> [SidecarDevice] {
            devicesCallCount += 1
            if holdsDevices {
                await withCheckedContinuation { continuation in
                    devicesContinuation = continuation
                }
            }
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

    private func makeModel(client: FakeClient, defaults: UserDefaults? = nil) -> DeviceListModel {
        let resolvedDefaults = defaults ?? UserDefaults(suiteName: "DeviceListModelTests-\(UUID().uuidString)") ?? .standard
        return DeviceListModel(client: client, defaults: resolvedDefaults)
    }

    @Test
    func loadDevicesPopulatesDevicesAndMarksLoaded() async {
        let client = FakeClient()
        client.devicesToReturn = [ipad, SidecarDevice(name: "Chase's MacBook Pro")]
        let model = makeModel(client: client)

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
        let model = makeModel(client: client)

        await model.loadDevices()

        #expect(model.hasLoaded)
        #expect(model.devices.isEmpty)
        #expect(model.errorMessage == SidecarError.frameworkUnavailable.errorDescription)
    }

    @Test
    func toggleConnectionConnectsWithSelectedTransport() async {
        let client = FakeClient()
        client.devicesToReturn = [ipad]
        let model = makeModel(client: client)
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
        let model = makeModel(client: client)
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
        let model = makeModel(client: client)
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
        let model = makeModel(client: client)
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
        let model = makeModel(client: client)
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
        let model = makeModel(client: client)

        await model.loadDevices()

        #expect(model.connectionState(for: ipad) == .connected(nil))
        #expect(model.connectionState(for: mac) == .disconnected)
    }

    @Test
    func loadDevicesClearsStaleConnectedState() async {
        let client = FakeClient()
        client.devicesToReturn = [ipad]
        let model = makeModel(client: client)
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
        let model = makeModel(client: client)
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
        let model = makeModel(client: client)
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
        let model = makeModel(client: client)
        await model.loadDevices()
        await model.toggleConnection(for: ipad)
        client.devicesToReturn = []

        await model.loadDevices()

        #expect(model.devices.isEmpty)
        #expect(model.connectionState(for: ipad) == .disconnected)
    }

    @Test
    func autoConnectSettingsPersist() async throws {
        let defaults = try #require(UserDefaults(suiteName: "DeviceListModelTests-\(UUID().uuidString)"))
        let model = makeModel(client: FakeClient(), defaults: defaults)

        model.autoConnectDeviceName = ipad.name
        model.isAutoConnectEnabled = true
        model.autoConnectTransport = .wired

        let restored = makeModel(client: FakeClient(), defaults: defaults)
        #expect(restored.isAutoConnectEnabled)
        #expect(restored.autoConnectDeviceName == ipad.name)
        #expect(restored.autoConnectTransport == .wired)
    }

    @Test
    func autoConnectTransportDefaultsToWirelessWhenStoredValueIsInvalid() throws {
        let defaults = try #require(UserDefaults(suiteName: "DeviceListModelTests-\(UUID().uuidString)"))
        defaults.set("bluetooth", forKey: DeviceListModel.autoConnectTransportKey)
        let model = makeModel(client: FakeClient(), defaults: defaults)

        #expect(model.autoConnectTransport == .wireless)
    }

    @Test
    func autoConnectUsesSelectedTransport() async throws {
        let defaults = try #require(UserDefaults(suiteName: "DeviceListModelTests-\(UUID().uuidString)"))
        defaults.set(true, forKey: DeviceListModel.autoConnectEnabledKey)
        defaults.set(ipad.name, forKey: DeviceListModel.autoConnectDeviceNameKey)
        defaults.set("wired", forKey: DeviceListModel.autoConnectTransportKey)
        let client = FakeClient()
        client.devicesToReturn = [ipad]
        let model = makeModel(client: client, defaults: defaults)

        let started = model.startAutoConnectToSelectedDevice(maxAttempts: 1, initialDelay: .zero, retryDelay: .zero)
        #expect(started)
        while model.isAutoConnecting {
            await Task.yield()
        }

        #expect(client.connectCount == 1)
        #expect(client.connectCall?.transport == .wired)
        #expect(model.connectionState(for: ipad) == .connected(.wired))
    }

    @Test
    func loadDevicesDoesNotOverwriteSelectedAutoConnectDevice() async throws {
        let defaults = try #require(UserDefaults(suiteName: "DeviceListModelTests-\(UUID().uuidString)"))
        defaults.set(true, forKey: DeviceListModel.autoConnectEnabledKey)
        defaults.set("Chase's iPad", forKey: DeviceListModel.autoConnectDeviceNameKey)
        let client = FakeClient()
        client.devicesToReturn = [SidecarDevice(name: "Chase's MacBook Pro")]
        let model = makeModel(client: client, defaults: defaults)

        await model.loadDevices()

        #expect(model.autoConnectDeviceName == "Chase's iPad")
    }

    @Test
    func autoConnectDisabledOrWithoutSelectedDeviceIsSkipped() async {
        let client = FakeClient()
        client.devicesToReturn = [ipad]
        let model = makeModel(client: client)

        #expect(!model.startAutoConnectToSelectedDevice(maxAttempts: 1, retryDelay: .zero))

        model.autoConnectDeviceName = ipad.name
        #expect(!model.startAutoConnectToSelectedDevice(maxAttempts: 1, retryDelay: .zero))

        #expect(client.connectCount == 0)
    }

    @Test
    func autoConnectTargetsSelectedDevice() async throws {
        let defaults = try #require(UserDefaults(suiteName: "DeviceListModelTests-\(UUID().uuidString)"))
        defaults.set(true, forKey: DeviceListModel.autoConnectEnabledKey)
        defaults.set("Chase's iPad", forKey: DeviceListModel.autoConnectDeviceNameKey)
        let client = FakeClient()
        client.devicesToReturn = [SidecarDevice(name: "Chase\u{2018}s iPad")]
        let model = makeModel(client: client, defaults: defaults)
        model.transport = .wired

        let started = model.startAutoConnectToSelectedDevice(maxAttempts: 1, initialDelay: .zero, retryDelay: .zero)
        #expect(started)
        while model.isAutoConnecting {
            await Task.yield()
        }

        #expect(client.connectCount == 1)
        #expect(client.connectCall?.transport == .wireless)
        #expect(model.connectionState(for: SidecarDevice(name: "Chase\u{2018}s iPad")).isConnected)
    }
    @Test
    func concurrentLoadDevicesCoalesce() async {
        let client = FakeClient()
        client.devicesToReturn = [ipad]
        client.holdsDevices = true
        let model = makeModel(client: client)

        let firstLoad = Task {
            await model.loadDevices()
        }
        while client.devicesContinuation == nil {
            await Task.yield()
        }
        let secondLoad = Task {
            await model.loadDevices()
        }
        await Task.yield()
        #expect(client.devicesCallCount == 1)

        client.devicesContinuation?.resume()
        client.devicesContinuation = nil
        await firstLoad.value
        await secondLoad.value

        #expect(client.devicesCallCount == 1)
        #expect(model.devices == [ipad])
        #expect(!model.isLoading)
    }

    @Test
    func loadDevicesCanonicalizesSelectedAutoConnectDeviceName() async throws {
        let defaults = try #require(UserDefaults(suiteName: "DeviceListModelTests-\(UUID().uuidString)"))
        defaults.set("Chase's iPad", forKey: DeviceListModel.autoConnectDeviceNameKey)
        let client = FakeClient()
        client.devicesToReturn = [SidecarDevice(name: "Chase\u{2018}s iPad")]
        let model = makeModel(client: client, defaults: defaults)

        await model.loadDevices()

        #expect(model.autoConnectDeviceName == "Chase\u{2018}s iPad")
    }

}
