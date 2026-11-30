//
//  ReferencePourExporter.swift
//  Pourfect
//
//  DEBUG only. Replays every scripted reference pour through the real simulation, headless
//  (the same fixed steps the display loop encodes, minus the render pass), reads the final
//  foam field back and writes it to Documents/ReferencePours as a 128² fixture
//  (`<pattern>.pfoam`) plus a 256² PNG preview. Launch with `-exportReferencePours YES`.
//
//  The fixtures are copied into PourfectTests/Fixtures/ReferencePours by hand:
//    xcrun simctl get_app_container booted com.afgaghifari.Pourfect data
//

#if DEBUG
import CoreGraphics
import Foundation
import ImageIO
import Metal
import SwiftUI
import UniformTypeIdentifiers
import simd
import os

@MainActor
enum ReferencePourExporter {
    /// Seconds after the pitcher lifts away before the field is read (the pour-end delay).
    static let settle: Double = 0.2
    static let fixtureResolution = 128
    /// Sloppy pours exported next to the clean ones, for score calibration.
    static let sloppyReferences: [(ScriptedPattern, ReferenceVariant)] = [
        (.monksHead, .muddy), (.heart, .muddy), (.heart, .offCentre), (.heart, .small),
        (.simpleTulip, .muddy), (.rosetta, .offCentre),
        (.wingedHeart, .ragged), (.rippleHeart, .ragged), (.rosetta, .ragged), (.basicSwan, .ragged),
    ]

    static func directory() throws -> URL {
        let docs = try FileManager.default.url(for: .documentDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        let dir = docs.appendingPathComponent("ReferencePours", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// Runs one scripted pour to its end and returns the full-resolution snapshot.
    static func run(_ pattern: ScriptedPattern, variant: ReferenceVariant = .clean,
                    device: MTLDevice, quality: SimulationQuality) async throws -> FoamSnapshot {
        let sim = try PourSimulation(device: device, quality: quality)
        let source = ScriptedStepSource(pattern: pattern, variant: variant)
        let total = Int(((source.script.duration + settle) / PourPhysics.stepDuration).rounded(.up))
        let batch = 30
        var done = 0
        while done < total {
            guard let cb = sim.commandQueue.makeCommandBuffer() else { break }
            cb.label = "Reference pour batch"
            for _ in 0..<min(batch, total - done) {
                sim.encodeStep(source.nextStep(), commandBuffer: cb)
                done += 1
            }
            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                cb.addCompletedHandler { _ in continuation.resume() }
                cb.commit()
            }
        }
        return await sim.snapshotFoam()
    }

    /// Exports every pattern. Returns a one-line summary per pattern.
    static func exportAll(quality: SimulationQuality) async -> [String] {
        let log = Logger(subsystem: "Pourfect", category: "ReferencePours")
        guard let device = MTLCreateSystemDefaultDevice() else { return ["No Metal device"] }
        var lines: [String] = []
        do {
            let dir = try directory()
            let jobs = ScriptedPattern.allCases.map { ($0, ReferenceVariant.clean) } + sloppyReferences
            for (pattern, variant) in jobs {
                let name = variant == .clean ? pattern.rawValue : "\(pattern.rawValue)-\(variant.rawValue)"
                let full = try await run(pattern, variant: variant, device: device, quality: quality)
                let fixture = full.downsampled(by: full.width / fixtureResolution)
                try fixture.encoded().write(to: dir.appendingPathComponent("\(name).pfoam"))
                let preview = full.downsampled(by: full.width / 256)
                try writePNG(preview, to: dir.appendingPathComponent("\(name).png"))
                let line = String(format: "%@ coverage %.1f%%", name, fixture.foamCoverage() * 100)
                log.notice("ReferencePour \(line, privacy: .public)")
                lines.append(line)
            }
            log.notice("ReferencePours written to \(dir.path, privacy: .public)")
            lines.append("Done: \(dir.path)")
        } catch {
            lines.append("Failed: \(error)")
        }
        return lines
    }

    /// Flat top-down preview: espresso → milky canvas → white foam. +y at the top.
    static func writePNG(_ s: FoamSnapshot, to url: URL) throws {
        var pixels = [UInt8](repeating: 255, count: s.width * s.height * 4)
        let espresso = SIMD3<Float>(0.42, 0.25, 0.14), milky = SIMD3<Float>(0.72, 0.55, 0.40), white = SIMD3<Float>(0.98, 0.97, 0.95)
        for row in 0..<s.height {
            for column in 0..<s.width {
                let i = s.index(column: column, row: row)
                let canvas = espresso + (milky - espresso) * min(max(s.milk[i], 0), 1)
                let opacity = 1 - exp(-3.6 * max(s.foam[i], 0))
                var c = canvas + (white - canvas) * opacity
                if simd_length(s.cupPoint(column: column, row: row)) > 1 { c = SIMD3(0.95, 0.95, 0.95) }
                let o = ((s.height - 1 - row) * s.width + column) * 4
                pixels[o] = UInt8(min(max(c.x, 0), 1) * 255)
                pixels[o + 1] = UInt8(min(max(c.y, 0), 1) * 255)
                pixels[o + 2] = UInt8(min(max(c.z, 0), 1) * 255)
            }
        }
        let provider = CGDataProvider(data: Data(pixels) as CFData)!
        let image = CGImage(width: s.width, height: s.height, bitsPerComponent: 8, bitsPerPixel: 32,
                            bytesPerRow: s.width * 4, space: CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                            provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
        guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else { return }
        CGImageDestinationAddImage(dest, image, nil)
        CGImageDestinationFinalize(dest)
    }
}

/// Tiny screen that runs the export and lists the result.
struct ReferencePourExportView: View {
    @State private var lines: [String] = ["Exporting reference pours…"]

    var body: some View {
        List(lines, id: \.self) { Text($0).font(.caption.monospaced()) }
            .task {
                let quality = MTLCreateSystemDefaultDevice().map(SimulationQuality.recommended(for:)) ?? .reduced
                lines = await ReferencePourExporter.exportAll(quality: quality)
            }
    }
}
#endif
