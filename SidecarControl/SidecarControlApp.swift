//
//  SidecarControlApp.swift
//  SidecarControl
//
//  Created by Chase Choi on 2026/12/27.
//

import AppKit
import SwiftUI

@main
struct SidecarControlApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Window("", id: "main") {
            ContentView(model: appDelegate.coordinator.deviceList)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 460, height: 420)

        Settings {
            SettingsView(
                headlessDisplay: appDelegate.coordinator.headlessDisplay,
                deviceList: appDelegate.coordinator.deviceList
            )
        }
    }
}

/// Runs launch-time work when the process starts instead of waiting for the
/// main window's content to appear, which can be delayed while headless.
final class AppDelegate: NSObject, NSApplicationDelegate {
    /// Delay the launch sound so it doesn't start while the login session is
    /// still starting up, which makes CoreAudio stutter and sound echoed.
    private static let launchSoundDelay: Duration = .milliseconds(1500)

    let coordinator = AppCoordinator()

    func applicationDidFinishLaunching(_ notification: Notification) {
        coordinator.start()
        Task { @MainActor in
            try? await Task.sleep(for: Self.launchSoundDelay)
            LaunchSound.playSavedSound()
        }
    }
}
