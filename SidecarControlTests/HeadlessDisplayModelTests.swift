//
//  HeadlessDisplayModelTests.swift
//  SidecarControlTests
//
//  Created by Chase Choi on 2026/12/27.
//

import CoreGraphics
import Foundation
import Testing
@testable import SidecarControl

@MainActor
struct HeadlessDisplayModelTests {
    private final class FakeBackend: VirtualDisplayBackend {
        var startedConfigurations: [VirtualDisplayConfiguration] = []
        var stopCount = 0
        var errorToThrow: (any Error)?

        func start(configuration: VirtualDisplayConfiguration) throws {
            if let errorToThrow {
                throw errorToThrow
            }
            startedConfigurations.append(configuration)
        }

        func stop() {
            stopCount += 1
        }
    }

    private nonisolated final class FakeProbe: DisplayProbing {
        var physicalIDs: [CGDirectDisplayID] = []

        func physicalDisplayIDs() -> [CGDirectDisplayID] {
            physicalIDs
        }
    }

    private func makeDefaults() throws -> UserDefaults {
        try #require(UserDefaults(suiteName: "HeadlessDisplayModelTests-\(UUID().uuidString)"))
    }

    private func makeModel(
        backend: FakeBackend,
        probe: FakeProbe,
        defaults: UserDefaults
    ) -> HeadlessDisplayModel {
        HeadlessDisplayModel(
            backend: backend,
            displayProbe: probe,
            defaults: defaults,
            startsObservingDisplays: false
        )
    }

    @Test
    func evaluateWithoutPhysicalDisplayStartsVirtualDisplay() throws {
        let backend = FakeBackend()
        let probe = FakeProbe()
        let model = makeModel(backend: backend, probe: probe, defaults: try makeDefaults())

        model.evaluate()

        #expect(backend.startedConfigurations == [.default])
        #expect(model.isVirtualDisplayActive)
        #expect(model.status == .active)
    }

    @Test
    func evaluateWithPhysicalDisplayStaysIdle() throws {
        let backend = FakeBackend()
        let probe = FakeProbe()
        probe.physicalIDs = [1]
        let model = makeModel(backend: backend, probe: probe, defaults: try makeDefaults())

        model.evaluate()

        #expect(backend.startedConfigurations.isEmpty)
        #expect(!model.isVirtualDisplayActive)
        #expect(model.hasPhysicalDisplay)
        #expect(model.status == .idle)
    }

    @Test
    func physicalDisplayAppearingAndDisappearingTogglesVirtualDisplay() throws {
        let backend = FakeBackend()
        let probe = FakeProbe()
        let model = makeModel(backend: backend, probe: probe, defaults: try makeDefaults())
        model.evaluate()
        #expect(model.isVirtualDisplayActive)

        probe.physicalIDs = [1]
        model.evaluate()
        #expect(!model.isVirtualDisplayActive)
        #expect(backend.stopCount == 1)
        #expect(model.status == .idle)

        probe.physicalIDs = []
        model.evaluate()
        #expect(model.isVirtualDisplayActive)
        #expect(backend.startedConfigurations.count == 2)
        #expect(model.status == .active)
    }

    @Test
    func changingConfigurationWhileActiveRestartsVirtualDisplay() throws {
        let backend = FakeBackend()
        let probe = FakeProbe()
        let model = makeModel(backend: backend, probe: probe, defaults: try makeDefaults())
        model.evaluate()

        let resolution = try #require(VirtualDisplayResolution.presets.first { $0.id == "2560x1440" })
        model.configuration = VirtualDisplayConfiguration(resolution: resolution, isHiDPI: false)

        #expect(backend.stopCount == 1)
        #expect(backend.startedConfigurations.last == VirtualDisplayConfiguration(resolution: resolution, isHiDPI: false))
        #expect(model.isVirtualDisplayActive)
    }

    @Test
    func changingConfigurationWhileIdleDoesNotStartVirtualDisplay() throws {
        let backend = FakeBackend()
        let probe = FakeProbe()
        probe.physicalIDs = [1]
        let model = makeModel(backend: backend, probe: probe, defaults: try makeDefaults())
        model.evaluate()

        model.configuration.isHiDPI = false

        #expect(backend.startedConfigurations.isEmpty)
        #expect(!model.isVirtualDisplayActive)
    }

    @Test
    func startFailureRecordsError() throws {
        let backend = FakeBackend()
        backend.errorToThrow = VirtualDisplayError.displayCreationFailed
        let probe = FakeProbe()
        let model = makeModel(backend: backend, probe: probe, defaults: try makeDefaults())

        model.evaluate()

        #expect(!model.isVirtualDisplayActive)
        #expect(model.status == .failed)
        #expect(model.lastError == VirtualDisplayError.displayCreationFailed.errorDescription)
    }

    @Test
    func attachingPhysicalDisplayClearsPreviousError() throws {
        let backend = FakeBackend()
        backend.errorToThrow = VirtualDisplayError.displayCreationFailed
        let probe = FakeProbe()
        let model = makeModel(backend: backend, probe: probe, defaults: try makeDefaults())
        model.evaluate()
        #expect(model.status == .failed)

        backend.errorToThrow = nil
        probe.physicalIDs = [1]
        model.evaluate()

        #expect(model.status == .idle)
        #expect(model.lastError == nil)
    }

    @Test
    func evaluateIsIdempotentWhileActive() throws {
        let backend = FakeBackend()
        let probe = FakeProbe()
        let model = makeModel(backend: backend, probe: probe, defaults: try makeDefaults())

        model.evaluate()
        model.evaluate()

        #expect(backend.startedConfigurations.count == 1)
        #expect(backend.stopCount == 0)
    }

    @Test
    func persistsAndRestoresConfiguration() throws {
        let defaults = try makeDefaults()
        let first = makeModel(backend: FakeBackend(), probe: FakeProbe(), defaults: defaults)
        let resolution = try #require(VirtualDisplayResolution.presets.first { $0.id == "2560x1440" })
        first.configuration = VirtualDisplayConfiguration(resolution: resolution, isHiDPI: false)

        let restored = makeModel(backend: FakeBackend(), probe: FakeProbe(), defaults: defaults)

        #expect(restored.configuration == VirtualDisplayConfiguration(resolution: resolution, isHiDPI: false))
    }
}
