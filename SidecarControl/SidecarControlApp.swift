//
//  SidecarControlApp.swift
//  SidecarControl
//
//  Created by Chase Choi on 2026/12/27.
//

import SwiftUI

@main
struct SidecarControlApp: App {
    var body: some Scene {
        Window("", id: "main") {
            ContentView()
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 460, height: 420)
    }
}
