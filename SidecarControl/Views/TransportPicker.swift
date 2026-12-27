//
//  TransportPicker.swift
//  SidecarControl
//
//  Created by Chase Choi on 2026/12/27.
//

import Foundation
import SwiftUI

struct TransportPicker: View {
    @Binding var transport: SidecarTransport

    var body: some View {
        Picker("Connection Type", selection: $transport) {
            ForEach(SidecarTransport.allCases, id: \.self) { transport in
                Label {
                    Text(transport.title)
                } icon: {
                    Image(systemName: transport.symbolName)
                }
                .tag(transport)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .help("Choose how to connect to the device.")
    }
}

struct WiredConnectionNotice: View {
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.yellow)
                .accessibilityHidden(true)
            Text(
                "Wired connections are experimental. The device must stay connected by cable for the whole session; it won't fall back to wireless or reconnect if the cable is unplugged.",
                comment: "Warning shown when the wired connection type is selected."
            )
            .font(.callout)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.yellow.opacity(0.12), ignoresSafeAreaEdges: [])
    }
}

extension SidecarTransport {
    var title: LocalizedStringResource {
        switch self {
        case .wireless:
            "Wireless"
        case .wired:
            "Wired"
        }
    }

    var symbolName: String {
        switch self {
        case .wireless:
            "wifi"
        case .wired:
            "cable.connector.horizontal"
        }
    }
}

#Preview("Wireless") {
    @Previewable @State var transport: SidecarTransport = .wireless
    TransportPicker(transport: $transport)
        .padding()
}

#Preview("Wired") {
    @Previewable @State var transport: SidecarTransport = .wired
    TransportPicker(transport: $transport)
        .padding()
}

#Preview("Wired Notice") {
    WiredConnectionNotice()
        .frame(width: 440)
}
