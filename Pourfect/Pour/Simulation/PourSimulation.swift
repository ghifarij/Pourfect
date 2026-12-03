//
//  PourSimulation.swift
//  Pourfect
//
//  2.5D layered latte-art surface simulation on Metal compute (research: Recommendation,
//  §2.2, §3.6) and its renderer (§4).
//
//  Per fixed step (dt = 1/60 s, identical on every device):
//   1. Bulk layer (CPU modal model → 128² height field): fill, tilt, slosh, swirl.
//   2. Source compatibility reduction (threadgroup memory, no SIMD-group ops).
//   3. Surface velocity 256²: MacCormack advection, jet drag/push, foam damping + yield,
//      variable-viscosity implicit diffusion, ∇·u = q projection (warm-started Jacobi),
//      free-slip wall.
//   4. Materials (F, C, M, age): MacCormack + min/max limiter, no explicit diffusion of F,
//      jet deposition/mixing/sink terms. Run at the tier resolution for display, and at 256²
//      for the foam → viscosity feedback, so physics never depends on the tier.
//   5. Advected crema texture coordinates (two phase-offset sets).
//
//  Threading: main actor (MTKView delegate). One command buffer per frame; the first encode
//  call on a new command buffer waits on a 3-deep semaphore that guards the uniform ring.
//

import Metal
import CoreGraphics
import QuartzCore
import simd
import os

enum PourSimulationError: Error, CustomStringConvertible {
    case shaderCompilation(String)
    case missingFunction(String)
    case resourceAllocation(String)

    var description: String {
        switch self {
        case .shaderCompilation(let m): "Shader compilation failed: \(m)"
        case .missingFunction(let m): "Missing shader function: \(m)"
        case .resourceAllocation(let m): "Could not allocate: \(m)"
        }
    }
}

final class PourSimulation {
    let device: MTLDevice
    /// Queue used for every simulation/render frame and for `snapshotFoam()`, so they stay ordered.
    let commandQueue: MTLCommandQueue
    let quality: SimulationQuality

    var tuning = SimulationTuning.standard
    /// sRGB colour around the cup (light mode by default; the app can switch it for dark mode).
    var backgroundColor = SIMD3<Float>(0.945, 0.929, 0.906)
    /// Honour Reduce Motion: heavily damped slosh, no swirl.
    var reduceMotion = false
    /// The guided pour's art and guide for the next render, or nil for none.
    var overlay: ArtOverlayFrame?
    private let overlayTextures: ArtOverlayTextures?

    /// The last step consumed, for the renderer and for callers that want the pose.
    private(set) var lastStep: PourStep?
    private(set) var bulkState = BulkState.empty

    // MARK: Constants

    static let velocityN = SimulationQuality.velocityResolution
    static let bulkN = SimulationQuality.bulkResolution
    static let viscosityIterations = 16
    static let pressureIterations = 40
    static let maxTimedStepsPerFrame = 8
    private static let framesInFlight = 3
    private static let ringSlotBytes = 64 * 1024
    private static let texcoordPeriod = 3.0
    private static let lipWidth: Float = 0.085
    private static let eyeHeight: Float = 7.0

    // MARK: GPU objects

    private let pipelines: [String: MTLComputePipelineState]
    private let renderPipeline: MTLRenderPipelineState
    private var vel: MTLTexture        // current surface velocity (RG16F)
    private var velS1: MTLTexture
    private var velS2: MTLTexture
    private var velS3: MTLTexture
    private var pressure: [MTLTexture] // r32Float ping-pong, warm-started
    private var pressureIndex = 0
    private let divergenceTex: MTLTexture
    private let alphaTex: MTLTexture
    private let bulkTex: MTLTexture
    private var matFine: [MTLTexture]  // [current, hat, next]
    private var matCoarse: [MTLTexture]
    private var texcoords: [MTLTexture]
    private let partials: MTLBuffer
    private let sourceResult: MTLBuffer
    private let uniformRing: [MTLBuffer]

    // MARK: Frame bookkeeping

    private let frameSemaphore = DispatchSemaphore(value: framesInFlight)
    private var currentCommandBuffer: MTLCommandBuffer?
    private var ringSlot = 0
    private var ringOffset = 0
    private var currentRecord: FrameRecord?
    private let timing = GPUTimingStore()
    private let counterBuffer: MTLCounterSampleBuffer?
    private static let samplesPerSlot = maxTimedStepsPerFrame * 2 + 1

    // MARK: CPU state

    private var bulk = BulkLiquidModel()
    private var previousImpact: SIMD2<Float>?
    private var simTime: Double = 0
    private var resetSeed: Float = 0

    // MARK: Init

    init(device: MTLDevice, quality: SimulationQuality) throws {
        self.device = device
        self.quality = quality
        guard let queue = device.makeCommandQueue() else { throw PourSimulationError.resourceAllocation("command queue") }
        queue.label = "Pour simulation"
        commandQueue = queue

        let options = MTLCompileOptions()
        options.mathMode = .safe
        options.languageVersion = .version2_4
        let library: MTLLibrary
        do {
            library = try device.makeLibrary(source: PourShaders.source, options: options)
        } catch {
            throw PourSimulationError.shaderCompilation(String(describing: error))
        }

        let kernelNames = [
            "bulkField", "reduceSource", "finalizeSource", "velocityAdvect", "velocityCorrect",
            "viscosityCoefficient", "viscosityJacobi", "divergence", "pressureJacobi", "subtractGradient",
            "materialAdvect", "materialCorrect", "texcoordAdvect",
            "initMaterials", "initTexcoords", "clearHalf", "clearFloat",
        ]
        var built: [String: MTLComputePipelineState] = [:]
        for name in kernelNames {
            guard let fn = library.makeFunction(name: name) else { throw PourSimulationError.missingFunction(name) }
            built[name] = try device.makeComputePipelineState(function: fn)
        }
        pipelines = built

        let rpd = MTLRenderPipelineDescriptor()
        guard let vfn = library.makeFunction(name: "fullscreenVertex"),
              let ffn = library.makeFunction(name: "cupFragment") else {
            throw PourSimulationError.missingFunction("render functions")
        }
        rpd.vertexFunction = vfn
        rpd.fragmentFunction = ffn
        rpd.colorAttachments[0].pixelFormat = PourSimulation.colorPixelFormat
        renderPipeline = try device.makeRenderPipelineState(descriptor: rpd)

        func tex(_ format: MTLPixelFormat, _ n: Int, _ label: String) throws -> MTLTexture {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: format, width: n, height: n, mipmapped: false)
            d.usage = [.shaderRead, .shaderWrite]
            d.storageMode = .private
            guard let t = device.makeTexture(descriptor: d) else { throw PourSimulationError.resourceAllocation(label) }
            t.label = label
            return t
        }
        let vn = Self.velocityN
        let mn = quality.materialResolution
        vel = try tex(.rg16Float, vn, "velocity")
        velS1 = try tex(.rg16Float, vn, "velocity scratch 1")
        velS2 = try tex(.rg16Float, vn, "velocity scratch 2")
        velS3 = try tex(.rg16Float, vn, "velocity scratch 3")
        pressure = [try tex(.r32Float, vn, "pressure A"), try tex(.r32Float, vn, "pressure B")]
        divergenceTex = try tex(.r32Float, vn, "divergence")
        alphaTex = try tex(.r16Float, vn, "viscosity")
        bulkTex = try tex(.rgba16Float, Self.bulkN, "bulk height field")
        matFine = try (0..<3).map { try tex(.rgba16Float, mn, "materials \($0)") }
        matCoarse = try (0..<3).map { try tex(.rgba16Float, vn, "materials coarse \($0)") }
        texcoords = try (0..<2).map { try tex(.rgba16Float, vn, "crema texcoords \($0)") }

        let groups = (vn / 16) * (vn / 16)
        guard let partialsBuffer = device.makeBuffer(length: groups * 16, options: .storageModePrivate),
              let result = device.makeBuffer(length: 16, options: .storageModePrivate) else {
            throw PourSimulationError.resourceAllocation("reduction buffers")
        }
        partials = partialsBuffer
        sourceResult = result
        uniformRing = try (0..<Self.framesInFlight).map { _ in
            guard let b = device.makeBuffer(length: Self.ringSlotBytes, options: .storageModeShared) else {
                throw PourSimulationError.resourceAllocation("uniform ring")
            }
            return b
        }
        counterBuffer = Self.makeCounterBuffer(device: device)
        overlayTextures = ArtOverlayTextures(device: device)

        reset()
    }

    static let colorPixelFormat: MTLPixelFormat = .bgra8Unorm_srgb

    private static func makeCounterBuffer(device: MTLDevice) -> MTLCounterSampleBuffer? {
        guard device.supportsCounterSampling(.atStageBoundary),
              let set = device.counterSets?.first(where: { $0.name == MTLCommonCounterSet.timestamp.rawValue }) else {
            return nil
        }
        let d = MTLCounterSampleBufferDescriptor()
        d.counterSet = set
        d.storageMode = .shared
        d.sampleCount = framesInFlight * samplesPerSlot
        return try? device.makeCounterSampleBuffer(descriptor: d)
    }

    // MARK: Public API

    /// Back to a fresh cup of espresso. Ordered after any frames already committed.
    func reset() {
        bulk.reset()
        bulkState = .empty
        previousImpact = nil
        lastStep = nil
        simTime = 0
        pressureIndex = 0
        resetSeed += 1.618

        guard let cb = commandQueue.makeCommandBuffer(), let enc = cb.makeComputeCommandEncoder() else { return }
        cb.label = "Pour reset"
        var u = StepUniforms()
        u.jetM = SIMD4(0, resetSeed, 0, 0)
        enc.setBytes(&u, length: MemoryLayout<StepUniforms>.stride, index: 0)
        for t in [vel, velS1, velS2, velS3] { dispatch(enc, "clearHalf", textures: [t], size: Self.velocityN) }
        for t in pressure + [divergenceTex] { dispatch(enc, "clearFloat", textures: [t], size: Self.velocityN) }
        for t in matFine { dispatch(enc, "initMaterials", textures: [t], size: quality.materialResolution) }
        for t in matCoarse { dispatch(enc, "initMaterials", textures: [t], size: Self.velocityN) }
        for t in texcoords { dispatch(enc, "initTexcoords", textures: [t], size: Self.velocityN) }
        enc.endEncoding()
        cb.commit()
    }

    /// Encodes one fixed simulation step (dt = `PourPhysics.stepDuration`).
    func encodeStep(_ step: PourStep, commandBuffer: MTLCommandBuffer) {
        beginFrameIfNeeded(commandBuffer)
        let dt = PourPhysics.stepDuration
        let state = bulk.advance(step, dt: dt, tuning: tuning, reduceMotion: reduceMotion)
        bulkState = state
        let jet = JetSubmodel.parameters(for: step.jet, tuning: tuning)

        let end = step.jet.impact
        let start = (jet.isPouring ? previousImpact : nil) ?? end
        previousImpact = jet.isPouring ? end : nil

        let previousTime = simTime
        simTime += dt
        let period = Self.texcoordPeriod
        var flags: Float = 0
        if floor(simTime / period) != floor(previousTime / period) { flags += 1 }
        if floor(simTime / period + 0.5) != floor(previousTime / period + 0.5) { flags += 2 }

        let vn = Float(Self.velocityN)
        let t = tuning
        var u = StepUniforms()
        u.time = SIMD4(Float(dt), Float(simTime), vn, 2 / vn)
        u.bulk0 = SIMD4(state.surfaceOffset, state.surfaceSlope.x, state.surfaceSlope.y, Float(CupBowl.rimHeight))
        u.bulk1 = SIMD4(state.wetCenter.x, state.wetCenter.y, state.wetRadius, state.wetStretchRate)
        u.bulk2 = SIMD4(state.wetCenterVelocity.x, state.wetCenterVelocity.y, state.sloshVelocity.x, state.sloshVelocity.y)
        u.bulk3 = SIMD4(state.swirl, state.bulkMilk, t.upwellingCrema, flags)
        u.jet0 = SIMD4(start.x, start.y, end.x, end.y)
        u.jet1 = SIMD4(step.jet.impactVelocity.x, step.jet.impactVelocity.y, jet.isPouring ? 1 : 0, simd_distance(start, end))
        u.jetF = SIMD4(jet.floatRate, jet.floatSigma, jet.foamTarget, jet.mixRate)
        u.jetS = SIMD4(jet.sinkRate, jet.sinkSigma, jet.sinkConsume, jet.cremaBreak)
        u.jetD = SIMD4(jet.dragRate, jet.dragSigma, jet.pushRate, jet.pushSigma)
        u.jetP = SIMD4(jet.push.x, jet.push.y, jet.plungeRate, jet.plungeSigma)
        u.jetM = SIMD4(jet.mixSigma, resetSeed, t.shearThinningRate, t.shearThinningExponent)
        u.visc0 = SIMD4(t.viscosityCrema, t.viscosityFoam, t.dampingCrema, t.dampingFoam)
        u.jetL = SIMD4(jet.floatLead.x, jet.floatLead.y, 0, 0)
        u.visc1 = SIMD4(t.yieldDeceleration, t.wallBand, t.cremaCompression, 0)

        guard let enc = makeStepEncoder(commandBuffer) else { return }
        enc.label = "Pour step"
        bindUniforms(&u, encoder: enc)
        let n = Self.velocityN

        dispatch(enc, "bulkField", textures: [bulkTex], size: Self.bulkN)

        enc.setBuffer(partials, offset: 0, index: 1)
        dispatch(enc, "reduceSource", textures: [bulkTex], size: n)
        var count = UInt32((n / 16) * (n / 16))
        enc.setBuffer(sourceResult, offset: 0, index: 2)
        enc.setBytes(&count, length: 4, index: 3)
        enc.setComputePipelineState(pipelines["finalizeSource"]!)
        enc.dispatchThreadgroups(MTLSize(width: 1, height: 1, depth: 1), threadsPerThreadgroup: MTLSize(width: 1, height: 1, depth: 1))

        // Velocity
        dispatch(enc, "velocityAdvect", textures: [vel, velS1], size: n)
        dispatch(enc, "velocityCorrect", textures: [vel, velS1, bulkTex, matCoarse[0], velS2], size: n)
        dispatch(enc, "viscosityCoefficient", textures: [velS2, matCoarse[0], alphaTex], size: n)
        var x = velS2
        let targets = [velS3, velS1]
        for i in 0..<Self.viscosityIterations {
            let out = targets[i % 2]
            dispatch(enc, "viscosityJacobi", textures: [velS2, x, alphaTex, bulkTex, out], size: n)
            x = out
        }
        dispatch(enc, "divergence", textures: [x, bulkTex, divergenceTex], size: n)
        for _ in 0..<Self.pressureIterations {
            dispatch(enc, "pressureJacobi", textures: [pressure[pressureIndex], divergenceTex, bulkTex, pressure[1 - pressureIndex]], size: n)
            pressureIndex = 1 - pressureIndex
        }
        dispatch(enc, "subtractGradient", textures: [x, pressure[pressureIndex], bulkTex, vel], size: n)

        // Materials: display tier, then the 256² physics copy.
        for coarse in [false, true] {
            let size = coarse ? n : quality.materialResolution
            let m = coarse ? matCoarse : matFine
            dispatch(enc, "materialAdvect", textures: [m[0], vel, m[1]], size: size)
            dispatch(enc, "materialCorrect", textures: [m[0], m[1], vel, bulkTex, m[2]], size: size)
            if coarse { matCoarse = [m[2], m[1], m[0]] } else { matFine = [m[2], m[1], m[0]] }
        }

        dispatch(enc, "texcoordAdvect", textures: [texcoords[0], vel, bulkTex, texcoords[1]], size: n)
        texcoords.swapAt(0, 1)

        enc.endEncoding()
        lastStep = step
    }

    /// Draws the cup into `renderPass` (typically an MTKView's current pass descriptor).
    /// - Parameters:
    ///   - geometry: cup placement in view points (the same `CupGeometry` the touch mapping uses).
    ///   - contentScale: drawable pixels per view point.
    func encodeRender(commandBuffer: MTLCommandBuffer, renderPass: MTLRenderPassDescriptor,
                      geometry: CupGeometry, contentScale: CGFloat) {
        beginFrameIfNeeded(commandBuffer)
        let scale = Float(contentScale)
        let pose = lastStep?.pose ?? .level
        let gravity = simd_length(pose.gravity) > 1e-3 ? simd_normalize(pose.gravity) : CupPose.level.gravity
        let phase = simTime / Self.texcoordPeriod
        let fa = Float(phase - floor(phase))
        let wA = 1 - abs(2 * fa - 1)
        let bg = SIMD3<Float>(
            powf(backgroundColor.x, 2.2), powf(backgroundColor.y, 2.2), powf(backgroundColor.z, 2.2)
        )
        let state = bulkState
        var r = RenderUniforms()
        r.view = SIMD4(Float(geometry.center.x) * scale, Float(geometry.center.y) * scale,
                       Float(geometry.radius) * scale, Float(simTime))
        r.gravity = SIMD4(gravity.x, gravity.y, gravity.z, tuning.foamOpacity)
        r.bulk0 = SIMD4(state.surfaceOffset, state.surfaceSlope.x, state.surfaceSlope.y, Float(CupBowl.rimHeight))
        r.background = SIMD4(bg.x, bg.y, bg.z, Self.lipWidth)
        r.blend = SIMD4(wA, 1 - wA, 1 / Float(quality.materialResolution), tuning.foamRelief)
        r.misc = SIMD4(Self.eyeHeight, 1.0, 0, 0)
        let overlay = self.overlay
        if let overlay, let overlayTextures {
            overlayTextures.update(with: overlay)
            r.art = SIMD4(overlay.front, ArtOverlayFrame.revealWidth, overlay.guideOpacity, overlay.outlineOpacity)
            r.art2 = SIMD4(overlay.guideDone, 1, 0, 0)
        }

        if let counterBuffer, let record = currentRecord {
            let a = renderPass.sampleBufferAttachments[0]!
            a.sampleBuffer = counterBuffer
            a.startOfVertexSampleIndex = MTLCounterDontSample
            a.endOfVertexSampleIndex = MTLCounterDontSample
            a.startOfFragmentSampleIndex = MTLCounterDontSample
            a.endOfFragmentSampleIndex = record.baseSample + Self.samplesPerSlot - 1
            record.renderSampled = true
        }
        guard let enc = commandBuffer.makeRenderCommandEncoder(descriptor: renderPass) else { return }
        renderPass.sampleBufferAttachments[0]!.sampleBuffer = nil
        enc.label = "Pour render"
        enc.setRenderPipelineState(renderPipeline)
        let (buffer, offset) = writeRing(&r)
        if let buffer {
            enc.setFragmentBuffer(buffer, offset: offset, index: 0)
        } else {
            enc.setFragmentBytes(&r, length: MemoryLayout<RenderUniforms>.stride, index: 0)
        }
        enc.setFragmentTexture(matFine[0], index: 0)
        enc.setFragmentTexture(texcoords[0], index: 1)
        if let t = overlayTextures {
            let on = overlay != nil
            enc.setFragmentTexture(on ? t.before ?? t.blankR : t.blankR, index: 2)
            enc.setFragmentTexture(on ? t.after ?? t.blankR : t.blankR, index: 3)
            enc.setFragmentTexture(on ? t.reveal ?? t.blankR : t.blankR, index: 4)
            enc.setFragmentTexture(on ? t.guide ?? t.blankRG : t.blankRG, index: 5)
            enc.setFragmentTexture(on ? t.outline ?? t.blankR : t.blankR, index: 6)
        }
        enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        enc.endEncoding()
    }

    /// One blit readback of the display-resolution F/C/M field, for pattern recognition.
    func snapshotFoam() async -> FoamSnapshot {
        let n = quality.materialResolution
        let length = n * n * 8
        guard let buffer = device.makeBuffer(length: length, options: .storageModeShared),
              let cb = commandQueue.makeCommandBuffer(),
              let blit = cb.makeBlitCommandEncoder() else {
            return FoamSnapshot(width: 1, height: 1, foam: [0], crema: [1], milk: [0])
        }
        cb.label = "Foam snapshot"
        blit.copy(from: matFine[0], sourceSlice: 0, sourceLevel: 0,
                  sourceOrigin: MTLOrigin(x: 0, y: 0, z: 0), sourceSize: MTLSize(width: n, height: n, depth: 1),
                  to: buffer, destinationOffset: 0, destinationBytesPerRow: n * 8, destinationBytesPerImage: length)
        blit.endEncoding()
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            cb.addCompletedHandler { _ in continuation.resume() }
            cb.commit()
        }
        let halves = Array(UnsafeBufferPointer(start: buffer.contents().assumingMemoryBound(to: UInt16.self), count: n * n * 4))
        return await Task.detached(priority: .userInitiated) {
            FoamSnapshot(width: n, height: n, halfRGBA: halves)
        }.value
    }

    /// Latest measured simulation GPU time per frame (ms), when the GPU supports
    /// stage-boundary timestamps. Read by `PourMetalView` for stats.
    var latestSimulationGPUMilliseconds: Double? { timing.latestSimulationMilliseconds }

    // MARK: Encoding helpers

    private func beginFrameIfNeeded(_ commandBuffer: MTLCommandBuffer) {
        if let current = currentCommandBuffer, current === commandBuffer { return }
        frameSemaphore.wait()
        currentCommandBuffer = commandBuffer
        ringSlot = (ringSlot + 1) % Self.framesInFlight
        ringOffset = 0
        let record = FrameRecord(baseSample: ringSlot * Self.samplesPerSlot, sampleCount: Self.samplesPerSlot)
        currentRecord = record
        let semaphore = frameSemaphore
        let timing = timing
        let counters = counterBuffer
        commandBuffer.addCompletedHandler { cb in
            timing.resolve(record: record, counters: counters, frameSeconds: cb.gpuEndTime - cb.gpuStartTime)
            semaphore.signal()
        }
    }

    private func makeStepEncoder(_ commandBuffer: MTLCommandBuffer) -> MTLComputeCommandEncoder? {
        let pd = MTLComputePassDescriptor()
        pd.dispatchType = .serial
        if let counterBuffer, let record = currentRecord, record.timedSteps < Self.maxTimedStepsPerFrame {
            let a = pd.sampleBufferAttachments[0]!
            a.sampleBuffer = counterBuffer
            a.startOfEncoderSampleIndex = record.baseSample + record.timedSteps * 2
            a.endOfEncoderSampleIndex = record.baseSample + record.timedSteps * 2 + 1
            record.timedSteps += 1
        }
        return commandBuffer.makeComputeCommandEncoder(descriptor: pd)
    }

    private func writeRing<T>(_ value: inout T) -> (MTLBuffer?, Int) {
        let size = MemoryLayout<T>.stride
        guard ringOffset + size <= Self.ringSlotBytes else { return (nil, 0) }
        let buffer = uniformRing[ringSlot]
        let offset = ringOffset
        withUnsafeBytes(of: &value) { raw in
            buffer.contents().advanced(by: offset).copyMemory(from: raw.baseAddress!, byteCount: size)
        }
        ringOffset += (size + 255) & ~255
        return (buffer, offset)
    }

    private func bindUniforms(_ u: inout StepUniforms, encoder: MTLComputeCommandEncoder) {
        let (buffer, offset) = writeRing(&u)
        if let buffer {
            encoder.setBuffer(buffer, offset: offset, index: 0)
        } else {
            encoder.setBytes(&u, length: MemoryLayout<StepUniforms>.stride, index: 0)
        }
    }

    private func dispatch(_ enc: MTLComputeCommandEncoder, _ name: String, textures: [MTLTexture], size: Int) {
        enc.setComputePipelineState(pipelines[name]!)
        for (i, t) in textures.enumerated() { enc.setTexture(t, index: i) }
        let groups = MTLSize(width: size / 16, height: size / 16, depth: 1)
        enc.dispatchThreadgroups(groups, threadsPerThreadgroup: MTLSize(width: 16, height: 16, depth: 1))
    }
}

// MARK: - Uniform layouts (must match PourShaders.swift)

nonisolated struct StepUniforms {
    var time = SIMD4<Float>.zero
    var bulk0 = SIMD4<Float>.zero
    var bulk1 = SIMD4<Float>.zero
    var bulk2 = SIMD4<Float>.zero
    var bulk3 = SIMD4<Float>.zero
    var jet0 = SIMD4<Float>.zero
    var jet1 = SIMD4<Float>.zero
    var jetF = SIMD4<Float>.zero
    var jetS = SIMD4<Float>.zero
    var jetD = SIMD4<Float>.zero
    var jetP = SIMD4<Float>.zero
    var jetM = SIMD4<Float>.zero
    var visc0 = SIMD4<Float>.zero
    var visc1 = SIMD4<Float>.zero
    var jetL = SIMD4<Float>.zero
}

nonisolated struct RenderUniforms {
    var view = SIMD4<Float>.zero
    var gravity = SIMD4<Float>.zero
    var bulk0 = SIMD4<Float>.zero
    var background = SIMD4<Float>.zero
    var blend = SIMD4<Float>.zero
    var misc = SIMD4<Float>.zero
    /// Guided pour overlay: reveal front, reveal width, guide opacity, outline opacity.
    var art = SIMD4<Float>.zero
    /// Guided pour overlay: guide done share, overlay on (1) or off (0), 0, 0.
    var art2 = SIMD4<Float>.zero
}

// MARK: - GPU timing

/// Per-frame bookkeeping shared with the command buffer's completion handler.
nonisolated final class FrameRecord: @unchecked Sendable {
    let baseSample: Int
    let sampleCount: Int
    var timedSteps = 0
    var renderSampled = false
    init(baseSample: Int, sampleCount: Int) {
        self.baseSample = baseSample
        self.sampleCount = sampleCount
    }
}

/// Resolves stage-boundary timestamps into simulation GPU time. Thread-safe.
nonisolated final class GPUTimingStore: @unchecked Sendable {
    private let lock = OSAllocatedUnfairLock<Double?>(initialState: nil)

    var latestSimulationMilliseconds: Double? { lock.withLock { $0 } }

    func resolve(record: FrameRecord, counters: MTLCounterSampleBuffer?, frameSeconds: Double) {
        guard let counters, record.timedSteps > 0, record.renderSampled, frameSeconds > 0 else { return }
        let count = record.sampleCount
        guard let data = try? counters.resolveCounterRange(record.baseSample..<(record.baseSample + count)) else { return }
        let stamps: [UInt64] = data.withUnsafeBytes { raw in
            Array(raw.bindMemory(to: MTLCounterResultTimestamp.self).map { $0.timestamp })
        }
        guard stamps.count == count else { return }
        let invalid = UInt64(MTLCounterErrorValue)
        var simTicks: UInt64 = 0
        var first: UInt64 = .max
        for i in 0..<record.timedSteps {
            let s = stamps[i * 2], e = stamps[i * 2 + 1]
            guard s != invalid, e != invalid, e >= s else { return }
            simTicks += e - s
            first = min(first, s)
        }
        let renderEnd = stamps[count - 1]
        guard renderEnd != invalid, renderEnd > first else { return }
        // Self-calibrating: the span from the first step to the end of the render ≈ the
        // command buffer's GPU time, so the tick unit cancels out.
        let ms = Double(simTicks) / Double(renderEnd - first) * frameSeconds * 1000
        lock.withLock { $0 = ms }
    }
}

