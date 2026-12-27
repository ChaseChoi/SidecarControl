//
//  DisplayProbe.swift
//  SidecarControl
//
//  Created by Chase Choi on 2026/12/27.
//

import CoreGraphics
import Darwin
import Foundation

nonisolated protocol DisplayProbing {
    /// Online displays that are real screens (including built-in displays),
    /// excluding virtual displays such as our own headless display.
    func physicalDisplayIDs() -> [CGDirectDisplayID]
}

nonisolated struct SystemDisplayProbe: DisplayProbing {
    func physicalDisplayIDs() -> [CGDirectDisplayID] {
        var displayIDs = [CGDirectDisplayID](repeating: 0, count: 32)
        var count: UInt32 = 0
        guard CGGetOnlineDisplayList(UInt32(displayIDs.count), &displayIDs, &count) == .success else {
            return []
        }
        return displayIDs.prefix(Int(count)).filter(Self.isPhysicalDisplay)
    }

    /// Vendor/model pair of the synthetic display macOS reports when no real
    /// display is attached (vendor "unkn", model "virt" in ASCII).
    private static let fallbackVendorID: UInt32 = 0x756E_6B6E
    private static let fallbackModelID: UInt32 = 0x7669_7274

    static func isPhysicalDisplay(_ displayID: CGDirectDisplayID) -> Bool {
        guard displayID != 0 else { return false }
        let vendorID = CGDisplayVendorNumber(displayID)
        if vendorID == CGVirtualDisplayBackend.vendorID {
            return false
        }
        if vendorID == fallbackVendorID, CGDisplayModelNumber(displayID) == fallbackModelID {
            return false
        }
        return !CoreDisplayInfo.isVirtual(displayID)
    }
}

/// Reads display metadata from the private CoreDisplay framework to detect
/// virtual displays (including AirPlay and Sidecar displays).
nonisolated enum CoreDisplayInfo {
    private typealias CreateInfoDictionary = @convention(c) (CGDirectDisplayID) -> Unmanaged<CFDictionary>?

    private static let createInfoDictionary: CreateInfoDictionary? = {
        // CoreDisplay lives in the dyld shared cache (no loadable file path), but
        // its symbols are already linked into the process through CoreGraphics.
        let rtldDefault = UnsafeMutableRawPointer(bitPattern: -2)
        guard let symbol = dlsym(rtldDefault, "CoreDisplay_DisplayCreateInfoDictionary") else {
            return nil
        }
        return unsafeBitCast(symbol, to: CreateInfoDictionary.self)
    }()

    static func isVirtual(_ displayID: CGDirectDisplayID) -> Bool {
        guard let createInfoDictionary,
              let unmanagedInfo = createInfoDictionary(displayID),
              let info = unmanagedInfo.takeRetainedValue() as NSDictionary?
        else { return false }
        let isVirtualDevice = info["kCGDisplayIsVirtualDevice"] as? Bool ?? false
        let isAirPlay = info["kCGDisplayIsAirPlay"] as? Bool ?? false
        return isVirtualDevice || isAirPlay
    }
}
