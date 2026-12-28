//
//  DeviceListModel.swift
//  SidecarControl
//
//  Created by Chase Choi on 2026/12/27.
//

import Foundation
import Observation
import os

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
    static let autoConnectEnabledKey = "autoConnectEnabled"
    static let autoConnectDeviceNameKey = "autoConnectDeviceName"
    static let autoConnectTransportKey = "autoConnectTransport"

    private static let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "SidecarControl",
        category: "AutoConnect"
    )

    private let client: any SidecarControlling
    private let defaults: UserDefaults
    private var autoConnectTask: Task<Void, Never>?
    private var autoConnectGeneration = 0
    private var loadTask: Task<Void, Never>?

    private(set) var devices: [SidecarDevice] = []
    private(set) var connectionStates: [SidecarDevice.ID: DeviceConnectionState] = [:]
    private(set) var hasLoaded = false
    private(set) var isLoading = false
    private(set) var isAutoConnecting = false
    var transport: SidecarTransport = .wireless
    var errorMessage: String?

    var isAutoConnectEnabled: Bool {
        didSet {
            guard isAutoConnectEnabled != oldValue else { return }
            defaults.set(isAutoConnectEnabled, forKey: Self.autoConnectEnabledKey)
            if !isAutoConnectEnabled {
                cancelAutoConnect()
            }
        }
    }

    /// Device name explicitly selected in Settings; empty means no device selected.
    var autoConnectDeviceName: String {
        didSet {
            guard autoConnectDeviceName != oldValue else { return }
            defaults.set(autoConnectDeviceName, forKey: Self.autoConnectDeviceNameKey)
        }
    }

    /// Transport used by Auto Connect, selected in Settings.
    var autoConnectTransport: SidecarTransport = .wireless {
        didSet {
            guard autoConnectTransport != oldValue else { return }
            defaults.set(autoConnectTransport.rawValue, forKey: Self.autoConnectTransportKey)
        }
    }

    init(client: any SidecarControlling = SidecarClient(), defaults: UserDefaults = .standard) {
        self.client = client
        self.defaults = defaults
        self.isAutoConnectEnabled = defaults.bool(forKey: Self.autoConnectEnabledKey)
        self.autoConnectDeviceName = defaults.string(forKey: Self.autoConnectDeviceNameKey) ?? ""
        self.autoConnectTransport =
            defaults.string(forKey: Self.autoConnectTransportKey)
                .flatMap(SidecarTransport.init(rawValue:)) ?? .wireless
    }

    func connectionState(for device: SidecarDevice) -> DeviceConnectionState {
        connectionStates[device.id] ?? .disconnected
    }

    func loadDevices() async {
        if let loadTask {
            await loadTask.value
            return
        }
        isLoading = true
        let task = Task { [weak self] in
            await self?.performLoadDevices()
            self?.isLoading = false
            self?.loadTask = nil
        }
        loadTask = task
        await task.value
    }

    private func performLoadDevices() async {
        do {
            let devices = try await client.devices()
            let connectedDevices = try await client.connectedDevices()
            self.devices = devices
            canonicalizeSelectedAutoConnectDeviceName(in: devices)
            reconcileConnectionStates(devices: devices, connectedDevices: connectedDevices)
        } catch {
            errorMessage = error.localizedDescription
        }
        hasLoaded = true
    }

    private func canonicalizeSelectedAutoConnectDeviceName(in devices: [SidecarDevice]) {
        guard !autoConnectDeviceName.isEmpty,
              let match = devices.first(where: { SidecarDevice.namesMatch($0.name, autoConnectDeviceName) }),
              match.name != autoConnectDeviceName
        else { return }
        autoConnectDeviceName = match.name
    }

    /// Auto-connect: waits `initialDelay` after launch, then looks up the named
    /// device and tries to connect up to `maxAttempts` times, waiting
    /// `retryDelay` between failures.
    func startAutoConnect(
        to deviceName: String,
        transport: SidecarTransport,
        maxAttempts: Int = 5,
        initialDelay: Duration = .seconds(5),
        retryDelay: Duration = .seconds(5)
    ) {
        cancelAutoConnect()
        guard maxAttempts > 0 else { return }
        autoConnectGeneration += 1
        let generation = autoConnectGeneration
        Self.logger.notice(
            "Auto-connect starting for \(deviceName, privacy: .public) via \(transport.rawValue, privacy: .public) in \(initialDelay.components.seconds, privacy: .public)s"
        )
        isAutoConnecting = true
        autoConnectTask = Task { [weak self] in
            defer {
                if let self, self.autoConnectGeneration == generation {
                    self.autoConnectTask = nil
                    self.isAutoConnecting = false
                }
            }
            do {
                try await Task.sleep(for: initialDelay)
            } catch {
                return
            }
            for attempt in 1...maxAttempts {
                guard !Task.isCancelled, let self else { return }
                if await self.autoConnectAttempt(to: deviceName, transport: transport, attempt: attempt) {
                    Self.logger.notice("Auto-connect succeeded on attempt \(attempt, privacy: .public)")
                    return
                }
                guard !Task.isCancelled else { return }
                guard attempt < maxAttempts else { break }
                Self.logger.notice(
                    "Auto-connect attempt \(attempt, privacy: .public)/\(maxAttempts, privacy: .public) failed; retrying in \(retryDelay.components.seconds, privacy: .public)s"
                )
                do {
                    try await Task.sleep(for: retryDelay)
                } catch {
                    return
                }
            }
            guard !Task.isCancelled else { return }
            Self.logger.error("Auto-connect to \(deviceName, privacy: .public) failed after \(maxAttempts, privacy: .public) attempts")
        }
    }

    /// Starts auto-connect for the device selected in Settings. Returns false
    /// when auto-connect is disabled or no device is selected.
    @discardableResult
    func startAutoConnectToSelectedDevice(
        maxAttempts: Int = 5,
        initialDelay: Duration = .seconds(5),
        retryDelay: Duration = .seconds(5)
    ) -> Bool {
        guard isAutoConnectEnabled else {
            Self.logger.notice("Auto-connect skipped: disabled")
            return false
        }
        guard !autoConnectDeviceName.isEmpty else {
            Self.logger.notice("Auto-connect skipped: no device selected")
            return false
        }
        startAutoConnect(
            to: autoConnectDeviceName,
            transport: autoConnectTransport,
            maxAttempts: maxAttempts,
            initialDelay: initialDelay,
            retryDelay: retryDelay
        )
        return true
    }

    func cancelAutoConnect() {
        autoConnectGeneration += 1
        autoConnectTask?.cancel()
        autoConnectTask = nil
        isAutoConnecting = false
    }

    private func autoConnectAttempt(
        to deviceName: String,
        transport: SidecarTransport,
        attempt: Int
    ) async -> Bool {
        await loadDevices()
        guard let device = devices.first(where: { SidecarDevice.namesMatch($0.name, deviceName) }) else {
            Self.logger.notice(
                "Auto-connect attempt \(attempt, privacy: .public): \(deviceName, privacy: .public) not found in \(self.devices.map(\.name), privacy: .public)"
            )
            return false
        }
        let currentState = connectionState(for: device)
        if currentState.isConnected {
            Self.logger.notice("Auto-connect: \(device.name, privacy: .public) already connected")
            return true
        }
        guard !currentState.isBusy else {
            Self.logger.notice("Auto-connect attempt \(attempt, privacy: .public): \(device.name, privacy: .public) is busy")
            return false
        }
        Self.logger.notice("Auto-connect attempt \(attempt, privacy: .public): connecting to \(device.name, privacy: .public) via \(transport.rawValue, privacy: .public)")
        await connect(to: device, transport: transport)
        let connected = connectionState(for: device).isConnected
        Self.logger.notice("Auto-connect attempt \(attempt, privacy: .public) \(connected ? "succeeded" : "failed", privacy: .public)")
        return connected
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

    private func connect(to device: SidecarDevice, transport selectedTransport: SidecarTransport? = nil) async {
        let transport = selectedTransport ?? self.transport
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
