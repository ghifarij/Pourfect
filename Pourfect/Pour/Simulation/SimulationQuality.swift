//
//  SimulationQuality.swift
//  Pourfect
//
//  Visual quality tier. Physics (velocity grid, dt, bulk model) is identical on every tier;
//  only the material (foam/crema) resolution changes.
//

import Metal

nonisolated enum SimulationQuality: String, Sendable, CaseIterable, Identifiable {
    /// 1024² materials. A15/A16 (Apple8 GPU family) and newer, the iPhone 15 primary target.
    case standard
    /// 512² materials. The A12 (iPhone XS/XR) floor and other pre-Apple8 GPUs.
    case reduced

    var id: String { rawValue }

    /// Side length of the RGBA16Float material field (F, C, M, age).
    var materialResolution: Int {
        switch self {
        case .standard: 1024
        case .reduced: 512
        }
    }

    /// Surface velocity / pressure grid. Same on every tier so a pour plays out identically.
    static let velocityResolution = 256
    /// Bulk height field (fill, tilt, slosh). Same on every tier.
    static let bulkResolution = 128

    /// Picks the tier for a GPU.
    static func recommended(for device: MTLDevice) -> SimulationQuality {
        recommended(supportsFamily: { device.supportsFamily($0) })
    }

    /// Pure selection rule, injectable for tests: Apple8 (A15/A16) and newer get `.standard`.
    static func recommended(supportsFamily: (MTLGPUFamily) -> Bool) -> SimulationQuality {
        supportsFamily(.apple8) ? .standard : .reduced
    }
}
