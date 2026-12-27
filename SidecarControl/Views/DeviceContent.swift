//
//  DeviceContent.swift
//  SidecarControl
//
//  Created by Chase Choi on 2026/12/27.
//

import SwiftUI

struct DeviceContent: View {
    let model: DeviceListModel

    var body: some View {
        if !model.hasLoaded {
            DeviceLoadingView()
        } else if model.devices.isEmpty {
            DeviceEmptyView(isRefreshing: model.isLoading, onRefresh: refresh)
        } else {
            List(model.devices) { device in
                DeviceRow(
                    device: device,
                    state: model.connectionState(for: device),
                    onToggle: { toggleConnection(for: device) }
                )
            }
            .listStyle(.inset)
        }
    }

    private func refresh() {
        Task {
            await model.loadDevices()
        }
    }

    private func toggleConnection(for device: SidecarDevice) {
        Task {
            await model.toggleConnection(for: device)
        }
    }
}

struct DeviceLoadingView: View {
    var body: some View {
        ProgressView("Looking for Devices…")
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct DeviceEmptyView: View {
    let isRefreshing: Bool
    let onRefresh: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label("No Devices Found", systemImage: "display")
        } description: {
            Text("Make sure your device is nearby, unlocked, and signed in with the same Apple Account.")
        } actions: {
            Button("Scan Again", action: onRefresh)
                .disabled(isRefreshing)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

#Preview("Loading") {
    DeviceLoadingView()
        .frame(width: 440, height: 300)
}

#Preview("Empty") {
    DeviceEmptyView(isRefreshing: false, onRefresh: {})
        .frame(width: 440, height: 300)
}
