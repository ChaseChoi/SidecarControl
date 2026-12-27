//
//  ContentView.swift
//  SidecarControl
//
//  Created by Chase Choi on 2026/12/27.
//

import SwiftUI

struct ContentView: View {
    @AppStorage(LaunchSound.preferenceKey) private var launchSoundName = ""
    @State private var hasPlayedLaunchSound = false
    @State private var model: DeviceListModel

    init(model: DeviceListModel = DeviceListModel()) {
        _model = State(initialValue: model)
    }

    var body: some View {
        @Bindable var model = model
        VStack(spacing: 0) {
            if model.transport == .wired {
                WiredConnectionNotice()
                    .transition(.opacity)
            }
            LaunchSoundPicker()
            Divider()
            DeviceContent(model: model)
        }
        .animation(.default, value: model.transport)
        .frame(minWidth: 440, minHeight: 360)
        .toolbar {
            ToolbarItem(placement: .principal) {
                TransportPicker(transport: $model.transport)
            }
            ToolbarItem(placement: .primaryAction) {
                Button("Refresh", systemImage: "arrow.clockwise") {
                    refresh()
                }
                .disabled(model.isLoading)
                .help("Scan for reachable Sidecar devices.")
                .keyboardShortcut("r", modifiers: .command)
            }
        }
        .task {
            await model.loadDevices()
        }
        .onAppear {
            guard !hasPlayedLaunchSound else { return }
            hasPlayedLaunchSound = true
            LaunchSound.play(launchSoundName)
        }
        .alert("Operation Failed", item: $model.errorMessage) { _ in
            Button("OK", role: .cancel) {}
        } message: { message in
            Text(message)
        }
    }

    private func refresh() {
        Task {
            await model.loadDevices()
        }
    }
}

#Preview {
    ContentView(model: DeviceListModel(client: PreviewSidecarClient()))
}

private struct PreviewSidecarClient: SidecarControlling {
    func devices() async throws -> [SidecarDevice] {
        [
            SidecarDevice(name: "Chase's iPad"),
            SidecarDevice(name: "Chase's MacBook Pro"),
        ]
    }

    func connectedDevices() async throws -> [SidecarDevice] {
        []
    }

    func connect(to device: SidecarDevice, transport: SidecarTransport) async throws {}

    func disconnect(from device: SidecarDevice) async throws {}
}
