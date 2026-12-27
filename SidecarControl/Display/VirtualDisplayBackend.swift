//
//  VirtualDisplayBackend.swift
//  SidecarControl
//
//  Created by Chase Choi on 2026/12/27.
//

import CoreGraphics
import Foundation
import os

enum VirtualDisplayError: LocalizedError {
    case displayCreationFailed
    case modeUnavailable
    case applySettingsFailed

    var errorDescription: String? {
        switch self {
        case .displayCreationFailed:
            "The virtual display could not be created."
        case .modeUnavailable:
            "The virtual display mode could not be created."
        case .applySettingsFailed:
            "The virtual display settings could not be applied."
        }
    }
}

protocol VirtualDisplayBackend {
    func start(configuration: VirtualDisplayConfiguration) throws
    func stop()
}

/// Creates and holds a CoreGraphics virtual display. Retaining the display
/// object keeps it online; releasing it disconnects the display.
final class CGVirtualDisplayBackend: VirtualDisplayBackend {
    /// Vendor ID shared with BetterDummy so the display can be recognized as
    /// virtual when probing for physical displays.
    nonisolated static let vendorID: UInt32 = 0xF0F0

    private static let productID: UInt32 = 0x0001
    /// Fixed serial number so macOS keeps the display's identity, arrangement,
    /// and preferences across launches and configuration changes.
    private static let serialNumber: UInt32 = 0x5C_D1_5C_01
    private static let displayName = "SidecarControl Display"
    private static let diagonalInches: Double = 24

    private static let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "SidecarControl",
        category: "HeadlessDisplay"
    )

    private var display: CGVirtualDisplay?

    func start(configuration: VirtualDisplayConfiguration) throws {
        stop()

        let descriptor = CGVirtualDisplayDescriptor()

        let width = configuration.resolution.width
        let height = configuration.resolution.height

        descriptor.queue = DispatchQueue.global(qos: .userInteractive)
        descriptor.name = Self.displayName
        // Primaries and white point taken from the Generic RGB profile, as in BetterDummy.
        descriptor.whitePoint = CGPoint(x: 0.950, y: 1.000)
        descriptor.redPrimary = CGPoint(x: 0.454, y: 0.242)
        descriptor.greenPrimary = CGPoint(x: 0.353, y: 0.674)
        descriptor.bluePrimary = CGPoint(x: 0.157, y: 0.084)
        descriptor.maxPixelsWide = UInt32(width)
        descriptor.maxPixelsHigh = UInt32(height)
        let diagonalRatio = (Self.diagonalInches * 25.4) / sqrt(Double(width * width + height * height))
        descriptor.sizeInMillimeters = CGSize(width: Double(width) * diagonalRatio, height: Double(height) * diagonalRatio)
        descriptor.serialNum = Self.serialNumber
        descriptor.productID = Self.productID
        descriptor.vendorID = Self.vendorID

        guard let display = CGVirtualDisplay(descriptor: descriptor) else {
            throw VirtualDisplayError.displayCreationFailed
        }
        guard let mode = CGVirtualDisplayMode(
            width: UInt32(width),
            height: UInt32(height),
            refreshRate: VirtualDisplayConfiguration.refreshRate
        ) else {
            throw VirtualDisplayError.modeUnavailable
        }
        let settings = CGVirtualDisplaySettings()
        settings.hiDPI = configuration.isHiDPI ? 1 : 0
        settings.modes = [mode]
        guard display.applySettings(settings) else {
            throw VirtualDisplayError.applySettingsFailed
        }

        self.display = display
        Self.logger.info(
            "Started virtual display \(width, privacy: .public)x\(height, privacy: .public) hiDPI=\(configuration.isHiDPI, privacy: .public) id=\(display.displayID, privacy: .public)"
        )
    }

    func stop() {
        guard let display else { return }
        self.display = nil
        Self.logger.info("Stopped virtual display id=\(display.displayID, privacy: .public)")
    }
}
