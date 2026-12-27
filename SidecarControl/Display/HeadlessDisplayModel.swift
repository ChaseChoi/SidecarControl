//
//  HeadlessDisplayModel.swift
//  SidecarControl
//
//  Created by Chase Choi on 2026/12/27.
//

import AppKit
import CoreGraphics
import Foundation
import Observation
import os

enum HeadlessDisplayStatus: Equatable, Sendable {
    case active
    case idle
    case failed
}

@Observable
final class HeadlessDisplayModel {
    static let resolutionDefaultsKey = "headlessDisplayResolution"
    static let hiDPIDefaultsKey = "headlessDisplayHiDPI"

    private static let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "SidecarControl",
        category: "HeadlessDisplay"
    )

    private let backend: any VirtualDisplayBackend
    private let displayProbe: any DisplayProbing
    private let defaults: UserDefaults
    @ObservationIgnored nonisolated(unsafe) private var isObservingDisplays = false
    @ObservationIgnored nonisolated(unsafe) private var wakeObserver: (any NSObjectProtocol)?
    @ObservationIgnored nonisolated(unsafe) private var notificationCenter: NotificationCenter?

    private(set) var isVirtualDisplayActive = false
    private(set) var hasPhysicalDisplay = false
    private(set) var lastError: String?

    @ObservationIgnored var onPhysicalDisplayChange: ((Bool) -> Void)?

    var configuration: VirtualDisplayConfiguration {
        didSet {
            guard configuration != oldValue else { return }
            persistConfiguration()
            restartIfActive()
        }
    }

    var status: HeadlessDisplayStatus {
        if isVirtualDisplayActive { return .active }
        if lastError != nil { return .failed }
        return .idle
    }

    init(
        backend: any VirtualDisplayBackend = CGVirtualDisplayBackend(),
        displayProbe: any DisplayProbing = SystemDisplayProbe(),
        defaults: UserDefaults = .standard,
        startsObservingDisplays: Bool = true
    ) {
        self.backend = backend
        self.displayProbe = displayProbe
        self.defaults = defaults
        self.configuration = Self.loadConfiguration(from: defaults)

        if startsObservingDisplays {
            startObservingDisplays()
            evaluate()
        }
    }

    deinit {
        if isObservingDisplays {
            CGDisplayRemoveReconfigurationCallback(
                displayReconfigurationCallback,
                Unmanaged.passUnretained(self).toOpaque()
            )
        }
        if let wakeObserver {
            notificationCenter?.removeObserver(wakeObserver)
        }
    }

    /// Reconciles the virtual display with the current user preference and
    /// connected displays. Creating the virtual display only when no physical
    /// display is attached keeps the feature idle while a real monitor is in use.
    func evaluate() {
        let physicalDisplayIDs = displayProbe.physicalDisplayIDs()
        let hasPhysicalDisplay = !physicalDisplayIDs.isEmpty
        let didChangePhysicalDisplay = self.hasPhysicalDisplay != hasPhysicalDisplay
        self.hasPhysicalDisplay = hasPhysicalDisplay
        if didChangePhysicalDisplay {
            onPhysicalDisplayChange?(hasPhysicalDisplay)
        }
        let shouldBeActive = !hasPhysicalDisplay

        if shouldBeActive {
            guard !isVirtualDisplayActive else {
                lastError = nil
                return
            }
            do {
                try backend.start(configuration: configuration)
                isVirtualDisplayActive = true
                lastError = nil
                Self.logger.info("Virtual display active because no physical display is attached")
            } catch {
                isVirtualDisplayActive = false
                lastError = error.localizedDescription
                Self.logger.error("Failed to start virtual display: \(error.localizedDescription, privacy: .public)")
            }
        } else {
            if isVirtualDisplayActive {
                backend.stop()
                isVirtualDisplayActive = false
                Self.logger.info("Virtual display stopped")
            }
            lastError = nil
        }
    }

    private func restartIfActive() {
        guard isVirtualDisplayActive else { return }
        backend.stop()
        isVirtualDisplayActive = false
        evaluate()
    }

    private func startObservingDisplays() {
        guard !isObservingDisplays else { return }
        isObservingDisplays = true
        CGDisplayRegisterReconfigurationCallback(
            displayReconfigurationCallback,
            Unmanaged.passUnretained(self).toOpaque()
        )
        let center = NSWorkspace.shared.notificationCenter
        notificationCenter = center
        wakeObserver = center.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] (_: Notification) in
            Task { @MainActor in
                self?.evaluate()
            }
        }
    }

    private func persistConfiguration() {
        defaults.set(configuration.resolution.id, forKey: Self.resolutionDefaultsKey)
        defaults.set(configuration.isHiDPI, forKey: Self.hiDPIDefaultsKey)
    }

    private static func loadConfiguration(from defaults: UserDefaults) -> VirtualDisplayConfiguration {
        var configuration = VirtualDisplayConfiguration.default
        if let identifier = defaults.string(forKey: resolutionDefaultsKey),
           let resolution = VirtualDisplayResolution(identifier: identifier) {
            configuration.resolution = resolution
        }
        if defaults.object(forKey: hiDPIDefaultsKey) != nil {
            configuration.isHiDPI = defaults.bool(forKey: hiDPIDefaultsKey)
        }
        return configuration
    }
}

private nonisolated func displayReconfigurationCallback(
    _ displayID: CGDirectDisplayID,
    _ flags: CGDisplayChangeSummaryFlags,
    _ context: UnsafeMutableRawPointer?
) {
    guard let context, !flags.contains(.beginConfigurationFlag) else { return }
    let model = Unmanaged<HeadlessDisplayModel>.fromOpaque(context).takeUnretainedValue()
    Task { @MainActor in
        model.evaluate()
    }
}
