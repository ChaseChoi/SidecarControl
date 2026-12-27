//
//  SidecarDevice.swift
//  SidecarControl
//
//  Created by Chase Choi on 2026/12/27.
//

nonisolated struct SidecarDevice: Identifiable, Hashable, Sendable {
    let name: String

    var id: String { name }
}

nonisolated extension SidecarDevice {
    static func namesMatch(_ lhs: String, _ rhs: String) -> Bool {
        lhs.lowercased() == rhs.lowercased()
    }
}
