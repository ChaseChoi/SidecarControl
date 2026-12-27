//
//  SidecarCoreAdapter.swift
//  SidecarControl
//
//  Created by Chase Choi on 2026/12/27.
//

import Darwin
import Foundation

/// Talks to the private SidecarCore framework through the Objective-C runtime,
/// mirroring the selectors used by SidecarLauncher.
final class SidecarCoreAdapter: SidecarCoreBackend {
    private static let frameworkPath = "/System/Library/PrivateFrameworks/SidecarCore.framework/SidecarCore"
    private static let frameworkHandle: UnsafeMutableRawPointer? = dlopen(frameworkPath, RTLD_LAZY)

    /// Transport value for wired sessions passed to `-[SidecarDisplayConfig setTransport:]`.
    /// The value is undocumented and was determined empirically by SidecarLauncher.
    private static let wiredTransportValue = 2

    private typealias Completion = @convention(block) (NSError?) -> Void

    private struct RawDevice {
        let name: String
        let object: NSObject
    }

    func deviceNames() throws -> [String] {
        let manager = try displayManager()
        return try rawDevices(using: manager).map(\.name)
    }

    func connectedDeviceNames() throws -> [String] {
        let manager = try displayManager()
        let selector = Selector(("connectedDevices"))
        guard manager.responds(to: selector) else {
            throw SidecarError.symbolUnavailable("SidecarDisplayManager.connectedDevices")
        }
        guard let devices = manager.perform(selector)?.takeUnretainedValue() as? [NSObject] else {
            throw SidecarError.unexpectedResponse("SidecarDisplayManager.connectedDevices did not return a device list.")
        }
        return try devices.map { try deviceName(of: $0) }
    }

    func connect(to deviceName: String, transport: SidecarTransport) async throws {
        let manager = try displayManager()
        let device = try rawDevice(named: deviceName, using: manager)
        try await runOperation { completion in
            switch transport {
            case .wireless:
                let selector = Selector(("connectToDevice:completion:"))
                guard manager.responds(to: selector) else {
                    throw SidecarError.symbolUnavailable("SidecarDisplayManager.connectToDevice:completion:")
                }
                _ = manager.perform(selector, with: device.object, with: completion)
            case .wired:
                try connectWired(device.object, using: manager, completion: completion)
            }
        }
    }

    func disconnect(from deviceName: String) async throws {
        let manager = try displayManager()
        let device = try rawDevice(named: deviceName, using: manager)
        try await runOperation { completion in
            let selector = Selector(("disconnectFromDevice:completion:"))
            guard manager.responds(to: selector) else {
                throw SidecarError.symbolUnavailable("SidecarDisplayManager.disconnectFromDevice:completion:")
            }
            _ = manager.perform(selector, with: device.object, with: completion)
        }
    }

    private func displayManager() throws -> NSObject {
        guard Self.frameworkHandle != nil else {
            throw SidecarError.frameworkUnavailable
        }
        guard let managerClass = NSClassFromString("SidecarDisplayManager") as? NSObject.Type else {
            throw SidecarError.symbolUnavailable("SidecarDisplayManager")
        }
        let selector = Selector(("sharedManager"))
        guard let manager = managerClass.perform(selector)?.takeUnretainedValue() as? NSObject else {
            throw SidecarError.symbolUnavailable("SidecarDisplayManager.sharedManager")
        }
        return manager
    }

    private func rawDevices(using manager: NSObject) throws -> [RawDevice] {
        let selector = Selector(("devices"))
        guard manager.responds(to: selector) else {
            throw SidecarError.symbolUnavailable("SidecarDisplayManager.devices")
        }
        guard let devices = manager.perform(selector)?.takeUnretainedValue() as? [NSObject] else {
            throw SidecarError.unexpectedResponse("SidecarDisplayManager.devices did not return a device list.")
        }
        return try devices.map { device in
            RawDevice(name: try deviceName(of: device), object: device)
        }
    }

    private func deviceName(of device: NSObject) throws -> String {
        let nameSelector = Selector(("name"))
        guard let name = device.perform(nameSelector)?.takeUnretainedValue() as? String else {
            throw SidecarError.unexpectedResponse("SidecarDevice.name did not return a string.")
        }
        return name
    }

    private func rawDevice(named name: String, using manager: NSObject) throws -> RawDevice {
        let devices = try rawDevices(using: manager)
        guard let device = devices.first(where: { SidecarDevice.namesMatch($0.name, name) }) else {
            throw SidecarError.deviceNotFound(name)
        }
        return device
    }

    private func connectWired(_ device: NSObject, using manager: NSObject, completion: @escaping Completion) throws {
        guard let configClass = NSClassFromString("SidecarDisplayConfig") as? NSObject.Type else {
            throw SidecarError.symbolUnavailable("SidecarDisplayConfig")
        }
        let config = configClass.init()

        let setTransportSelector = Selector(("setTransport:"))
        guard config.responds(to: setTransportSelector) else {
            throw SidecarError.symbolUnavailable("SidecarDisplayConfig.setTransport:")
        }
        typealias SetTransport = @convention(c) (AnyObject?, Selector, Int) -> Void
        let setTransport = unsafeBitCast(config.method(for: setTransportSelector), to: SetTransport.self)
        setTransport(config, setTransportSelector, Self.wiredTransportValue)

        let connectSelector = Selector(("connectToDevice:withConfig:completion:"))
        guard manager.responds(to: connectSelector) else {
            throw SidecarError.symbolUnavailable("SidecarDisplayManager.connectToDevice:withConfig:completion:")
        }
        // NSObject.perform only supports two arguments, so the three-argument selector is called via its IMP.
        typealias ConnectWithConfig = @convention(c) (AnyObject?, Selector, AnyObject, AnyObject, Completion) -> Void
        let connect = unsafeBitCast(manager.method(for: connectSelector), to: ConnectWithConfig.self)
        connect(manager, connectSelector, device, config, completion)
    }

    private func runOperation(_ operation: (@escaping Completion) throws -> Void) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
            let completion = Self.makeCompletion(continuation)
            do {
                try operation(completion)
            } catch {
                continuation.resume(throwing: error)
            }
        }
    }

    private nonisolated static func makeCompletion(
        _ continuation: CheckedContinuation<Void, any Error>
    ) -> Completion {
        { error in
            if let error {
                continuation.resume(throwing: SidecarError.operationFailed(underlying: error))
            } else {
                continuation.resume()
            }
        }
    }
}
