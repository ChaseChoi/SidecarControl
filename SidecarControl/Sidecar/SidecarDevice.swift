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
        normalizedName(lhs) == normalizedName(rhs)
    }

    /// Normalizes case and common typographic apostrophes/quotes, since
    /// SidecarCore may report device names with characters such as "‘".
    private static func normalizedName(_ name: String) -> String {
        var normalized = name
        for quote in ["\u{2018}", "\u{2019}", "\u{201B}", "\u{02BC}", "\u{0060}"] {
            normalized = normalized.replacingOccurrences(of: quote, with: "'")
        }
        return normalized.lowercased()
    }
}
