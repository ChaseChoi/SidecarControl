//
//  SidecarControlApp.swift
//  SidecarControl
//
//  Created by Chase Choi on 2026/12/27.
//

import SwiftUI

@main
struct SidecarControlApp: App {
    @State private var coordinator = AppCoordinator()

    var body: some Scene {
        Window("", id: "main") {
            ContentView(model: coordinator.deviceList)
                .task {
                    coordinator.start()
                }
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 460, height: 420)

        Settings {
            SettingsView(
                headlessDisplay: coordinator.headlessDisplay,
                deviceList: coordinator.deviceList
            )
        }
    }
}
