//
//  AppCoordinator.swift
//  SidecarControl
//
//  Created by Chase Choi on 2026/12/27.
//

import Foundation

/// Owns app-level lifetimes for the main models and coordinates Auto Connect
/// with physical display changes independently of the window's lifetime.
final class AppCoordinator {
    private static let autoConnectMaxAttempts = 5

    let headlessDisplay: HeadlessDisplayModel
    let deviceList: DeviceListModel
    private var hasConsideredAutoConnect = false

    init(
        headlessDisplay: HeadlessDisplayModel = HeadlessDisplayModel(),
        deviceList: DeviceListModel = DeviceListModel()
    ) {
        self.headlessDisplay = headlessDisplay
        self.deviceList = deviceList
        headlessDisplay.onPhysicalDisplayChange = { [weak self] hasPhysicalDisplay in
            // Auto-connect only runs at launch while headless. A monitor plugged
            // in afterwards cancels pending retries; a monitor unplugged after
            // launch does not start auto-connect.
            if hasPhysicalDisplay {
                self?.deviceList.cancelAutoConnect()
            }
        }
    }

    /// Called when the main window appears. Runs auto-connect once per launch
    /// if the Mac started headless.
    func start() {
        guard !hasConsideredAutoConnect else { return }
        hasConsideredAutoConnect = true
        guard !headlessDisplay.hasPhysicalDisplay else { return }
        deviceList.startAutoConnectToSelectedDevice(maxAttempts: Self.autoConnectMaxAttempts)
    }
}
