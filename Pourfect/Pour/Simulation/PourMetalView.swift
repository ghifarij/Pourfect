//
//  PourMetalView.swift
//  Pourfect
//
//  SwiftUI host for the pour simulation. Runs an MTKView at the display's maximum rate,
//  steps physics on a fixed 1/60 s clock (accumulator, capped catch-up), renders every
//  display frame, one command buffer per frame.
//

import SwiftUI
import MetalKit
import QuartzCore
import Foundation

struct PourMetalView: UIViewRepresentable {
    let stepSource: PourStepSource
    let quality: SimulationQuality
    /// sRGB colour around the cup.
    var backgroundColor: SIMD3<Float> = SIMD3(0.945, 0.929, 0.906)
    let onStats: (SimulationStats) -> Void
    /// Called once the simulation exists (or with the error if Metal setup failed). Debug/integration hook.
    var onReady: ((Result<PourSimulation, Error>) -> Void)? = nil

    init(stepSource: PourStepSource, quality: SimulationQuality,
         backgroundColor: SIMD3<Float> = SIMD3(0.945, 0.929, 0.906),
         onStats: @escaping (SimulationStats) -> Void,
         onReady: ((Result<PourSimulation, Error>) -> Void)? = nil) {
        self.stepSource = stepSource
        self.quality = quality
        self.backgroundColor = backgroundColor
        self.onStats = onStats
        self.onReady = onReady
    }

    func makeCoordinator() -> Renderer { Renderer() }

    func makeUIView(context: Context) -> MTKView {
        let view = PourMTKView(frame: .zero, device: MTLCreateSystemDefaultDevice())
        view.colorPixelFormat = PourSimulation.colorPixelFormat
        view.framebufferOnly = true
        view.enableSetNeedsDisplay = false
        view.isPaused = false
        view.autoResizeDrawable = true
        let bg = backgroundColor
        view.clearColor = MTLClearColor(red: Double(bg.x), green: Double(bg.y), blue: Double(bg.z), alpha: 1)
        view.isAccessibilityElement = true
        view.accessibilityLabel = "Cup of espresso"
        let renderer = context.coordinator
        renderer.configure(view: view, quality: quality, stepSource: stepSource, onStats: onStats, onReady: onReady)
        renderer.simulation?.backgroundColor = backgroundColor
        view.delegate = renderer
        return view
    }

    func updateUIView(_ view: MTKView, context: Context) {
        let renderer = context.coordinator
        renderer.onStats = onStats
        renderer.simulation?.backgroundColor = backgroundColor
        renderer.simulation?.reduceMotion = context.environment.accessibilityReduceMotion
        if renderer.stepSource !== stepSource {
            renderer.stepSource = stepSource
            renderer.restart()
        }
    }

    static func dismantleUIView(_ view: MTKView, coordinator: Renderer) {
        view.isPaused = true
        view.delegate = nil
    }

    // MARK: - Renderer

    final class Renderer: NSObject, MTKViewDelegate {
        private(set) var simulation: PourSimulation?
        var stepSource: PourStepSource?
        var onStats: (SimulationStats) -> Void = { _ in }
        private var accumulator = FixedTimestepAccumulator()
        private var window = FrameStatsWindow(window: 2)
        private var lastFrameTime: CFTimeInterval?
        private var lastStatsReport: CFTimeInterval = 0
        private let gpuTimes = GPUFrameTimes()

        func configure(view: MTKView, quality: SimulationQuality, stepSource: PourStepSource,
                       onStats: @escaping (SimulationStats) -> Void,
                       onReady: ((Result<PourSimulation, Error>) -> Void)?) {
            self.stepSource = stepSource
            self.onStats = onStats
            // Delivered on the next main-queue turn: SwiftUI ignores state changes made while
            // it is building the view.
            func report(_ result: Result<PourSimulation, Error>) {
                guard let onReady else { return }
                DispatchQueue.main.async { onReady(result) }
            }
            guard let device = view.device else {
                report(.failure(PourSimulationError.resourceAllocation("Metal device")))
                return
            }
            do {
                let sim = try PourSimulation(device: device, quality: quality)
                simulation = sim
                report(.success(sim))
            } catch {
                print("PourSimulation init failed: \(error)")
                report(.failure(error))
            }
        }

        func restart() {
            simulation?.reset()
            accumulator.reset()
            lastFrameTime = nil
        }

        func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

        func draw(in view: MTKView) {
            guard let sim = simulation, let source = stepSource else { return }
            let now = CACurrentMediaTime()
            let elapsed = lastFrameTime.map { now - $0 } ?? 0
            lastFrameTime = now
            let steps = accumulator.advance(by: elapsed)

            guard let cb = sim.commandQueue.makeCommandBuffer() else { return }
            cb.label = "Pour frame"
            for _ in 0..<steps {
                sim.encodeStep(source.nextStep(), commandBuffer: cb)
            }
            sim.overlay = (source as? ArtOverlaySource)?.artOverlayFrame()
            // Fetch the drawable as late as possible.
            if let pass = view.currentRenderPassDescriptor, let drawable = view.currentDrawable {
                let bounds = view.bounds.size
                let scale = bounds.width > 0 ? view.drawableSize.width / bounds.width : view.contentScaleFactor
                sim.encodeRender(commandBuffer: cb, renderPass: pass,
                                 geometry: CupGeometry.fitting(bounds), contentScale: scale)
                cb.present(drawable)
            }
            let gpuTimes = gpuTimes
            cb.addCompletedHandler { buffer in
                let ms = (buffer.gpuEndTime - buffer.gpuStartTime) * 1000
                if ms > 0 { gpuTimes.push(ms) }
            }
            cb.commit()

            if elapsed > 0 { window.recordFrame(at: now, interval: elapsed, steps: steps) }
            for ms in gpuTimes.drain() {
                window.recordGPU(at: now, frameMilliseconds: ms, simulationMilliseconds: sim.latestSimulationGPUMilliseconds)
            }
            if now - lastStatsReport > 0.5 {
                lastStatsReport = now
                onStats(window.stats(thermalState: ProcessInfo.processInfo.thermalState))
            }
        }
    }
}

/// MTKView that asks for the screen's maximum refresh rate once it is on screen.
/// (Above 60 Hz on iPhone also needs `CADisableMinimumFrameDurationOnPhone` in Info.plist.)
private final class PourMTKView: MTKView {
    override func didMoveToWindow() {
        super.didMoveToWindow()
        if let screen = window?.windowScene?.screen {
            preferredFramesPerSecond = screen.maximumFramesPerSecond
        }
    }
}

/// GPU frame times handed from completion handlers back to the main thread.
nonisolated final class GPUFrameTimes: @unchecked Sendable {
    private let lock = NSLock()
    private var pending: [Double] = []

    func push(_ ms: Double) {
        lock.lock(); pending.append(ms); lock.unlock()
    }

    func drain() -> [Double] {
        lock.lock(); defer { lock.unlock() }
        let out = pending
        pending.removeAll(keepingCapacity: true)
        return out
    }
}
