//
//  VirtualDisplayConfiguration.swift
//  SidecarControl
//
//  Created by Chase Choi on 2026/12/27.
//

import Foundation

struct VirtualDisplayResolution: Hashable, Identifiable, Sendable {
    let width: Int
    let height: Int

    var id: String { "\(width)x\(height)" }
    var title: String { "\(width) × \(height)" }

    static let presets: [VirtualDisplayResolution] = [
        VirtualDisplayResolution(width: 1280, height: 720),
        VirtualDisplayResolution(width: 1440, height: 900),
        VirtualDisplayResolution(width: 1600, height: 900),
        VirtualDisplayResolution(width: 1920, height: 1080),
        VirtualDisplayResolution(width: 1920, height: 1200),
        VirtualDisplayResolution(width: 2560, height: 1440),
        VirtualDisplayResolution(width: 2560, height: 1600),
        VirtualDisplayResolution(width: 3840, height: 2160),
    ]

    static let `default` = VirtualDisplayResolution(width: 1920, height: 1080)

    init(width: Int, height: Int) {
        self.width = width
        self.height = height
    }

    init?(identifier: String) {
        let parts = identifier.split(separator: "x")
        guard parts.count == 2,
              let width = Int(parts[0]),
              let height = Int(parts[1]),
              width > 0,
              height > 0
        else { return nil }
        self.init(width: width, height: height)
    }
}

struct VirtualDisplayConfiguration: Equatable, Sendable {
    var resolution: VirtualDisplayResolution = .default
    var isHiDPI = true

    static let refreshRate: Double = 60
    static let `default` = VirtualDisplayConfiguration()
}
