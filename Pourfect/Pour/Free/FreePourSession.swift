//
//  FreePourSession.swift
//  Pourfect
//
//  The pour screen's step source for the free Home pour (DECISIONS "Free Home pour, Gallery
//  tutorials, 9 patterns"). Each fixed step it reads the finger and the cup's tilt, advances
//  `FreePourEngine`, and turns the leading pattern's stream into a `PourStep` exactly as the
//  tutorial does (`GuidedPourStream`): the base fill dives, the leader's matched moves draw
//  its art, and milk off them is a real low pour that floats stray white.
//
//  As the renderer's `ArtOverlaySource` it shows the leader's art move by move, with no
//  guide or outline. When the leader changes, the new art spreads out from the centre over
//  `crossfadeDuration` (built off the main actor); with Reduce Motion it simply swaps.
//

import CoreGraphics
import Foundation
import Observation
import simd

@Observable
final class FreePourSession: PourScreenSession {
    let tuning: PourTuning

    var geometry: CupGeometry {
        didSet { tracker.geometry = geometry }
    }

    private(set) var engine = FreePourEngine()
    private(set) var latestStep: PourStep
    /// What the screen's chrome shows; changes only at a stage boundary.
    private(set) var hud = FreePourHUD()
    private(set) var generation = 0

    @ObservationIgnored var reduceMotion = false
    @ObservationIgnored let motion: any CupMotionSource
    @ObservationIgnored var haptics: (any PourHapticsOutput)?
    @ObservationIgnored private var tracker: TouchStreamTracker
    @ObservationIgnored private var stepIndex = 0
    /// Each pattern's art, as it arrives.
    @ObservationIgnored private var arts: [Pattern: GuidedPourArt] = [:]

    // Art on screen.
    /// Whose art is on screen (index into `FreePourEngine.patterns`).
    @ObservationIgnored private var shown: Int?
    /// The frame most recently handed to the renderer.
    @ObservationIgnored private var lastFrame: ArtOverlayFrame?
    /// A crossfade in progress and how far along it is (s).
    @ObservationIgnored private var fade: (frame: ArtOverlayFrame, elapsed: Float)?
    /// The leader a crossfade is being built for.
    @ObservationIgnored private var fadeTarget: Int?
    @ObservationIgnored private var fadeBuild: Task<Void, Never>?
    @ObservationIgnored private var fadeCount = 0

    /// How long the art takes to change to a new leader (s).
    static let crossfadeDuration: Float = 0.35

    init(motion: any CupMotionSource, haptics: (any PourHapticsOutput)? = nil,
         geometry: CupGeometry = .fitting(CGSize(width: 393, height: 852)), tuning: PourTuning = .standard) {
        self.motion = motion
        self.haptics = haptics
        self.geometry = geometry
        self.tuning = tuning
        tracker = TouchStreamTracker(geometry: geometry, tuning: tuning)
        latestStep = PourStep(jet: .idle, pose: .level, fillFraction: PourChoreography.espressoFill, time: 0)
    }

    // MARK: Lifecycle

    func start() {
        motion.start()
        haptics?.prepare()
    }

    func stop() {
        motion.stop()
        haptics?.stopAll()
        fadeBuild?.cancel()
    }

    func loadArt(side: Int) async {
        await withTaskGroup(of: GuidedPourArt.self) { group in
            for pattern in FreePourEngine.patterns {
                group.addTask {
                    await GuidedPourArtCache.shared.art(for: .of(pattern), side: side, guides: false)
                }
            }
            for await art in group { arts[art.pattern] = art }
        }
    }

    func reset() {
        tracker.reset()
        engine = FreePourEngine()
        stepIndex = 0
        generation += 1
        latestStep = PourStep(jet: .idle, pose: motion.currentPose, fillFraction: engine.fill, time: 0)
        hud = FreePourHUD()
        haptics?.stopAll()
        shown = nil
        lastFrame = nil
        fade = nil
        fadeTarget = nil
        fadeBuild?.cancel()
    }

    var hasEnded: Bool { hud.ending != nil }

    func result() -> PourResult {
        guard let verdict = engine.verdict else {
            // Ended before drawing began (can't happen today: the fill never fills the cup).
            return PourResult(pattern: nil, closest: .monksHead, confidence: 0, score: 0,
                              breakdown: ScoreBreakdown(shape: 0, symmetry: 0, centering: 0, size: 0, definition: 0),
                              tip: PourTip(.pourTheMoves), miss: .noMatch)
        }
        return verdict.result
    }

    // MARK: Input

    func handleTouch(_ event: PourTouchEvent) {
        tracker.ingest(event)
    }

    // MARK: PourStepSource

    func nextStep() -> PourStep {
        let dt = PourPhysics.stepDuration
        let time = Double(stepIndex) * dt
        stepIndex += 1
        tracker.advanceStep(dt: dt)
        let pose = motion.currentPose

        let output = engine.update(dt: Float(dt), isPressed: tracker.isTouching, impact: tracker.impact)
        if let haptics {
            haptics.apply(cue(for: output))
            if engine.isFinished { haptics.stopAll() }
        }
        advanceFade(dt: Float(dt))
        followLeader()
        let next = FreePourHUD(engine)
        if next != hud { hud = next }
        let step = PourStep(jet: GuidedPourStream.jet(for: output.stream, tracker: tracker, tuning: tuning),
                            pose: pose, fillFraction: engine.fill, time: time)
        latestStep = step
        return step
    }

    private func cue(for output: FreePourEngine.Output) -> PourHapticCue {
        var cue = GuidedPourStream.cue(for: output.stream)
        if output.events.contains(.leaderMoveCompleted) { cue.transients.append(.foamSurfaced) }
        return cue
    }

    // MARK: ArtOverlaySource

    func artOverlayFrame() -> ArtOverlayFrame? {
        let frame: ArtOverlayFrame?
        if let fade {
            var faded = fade.frame
            faded.front = min(fade.elapsed / Self.crossfadeDuration, 1)
            frame = faded
        } else if let shown {
            frame = liveFrame(for: shown)
        } else {
            frame = nil
        }
        lastFrame = frame
        return frame
    }

    /// Pattern `index`'s art for what its engine has drawn, or nil before its art exists.
    private func liveFrame(for index: Int) -> ArtOverlayFrame? {
        guard index < engine.candidates.count, let art = arts[FreePourEngine.patterns[index]] else { return nil }
        return art.frame(for: engine.candidates[index], keyBase: generation * 10_000 + index * 100, showsGuides: false)
    }

    private func advanceFade(dt: Float) {
        guard var current = fade else { return }
        current.elapsed += dt
        fade = current.elapsed >= Self.crossfadeDuration ? nil : current
    }

    /// Shows the leader's art: at once the first time, with Reduce Motion, or when there's
    /// nothing to fade from; otherwise through a crossfade built off the main actor.
    private func followLeader() {
        guard let leader = engine.leader.index, leader != shown, leader != fadeTarget else { return }
        guard reduceMotion == false, let from = lastFrame, let to = liveFrame(for: leader) else {
            if liveFrame(for: leader) != nil || shown == nil {
                shown = leader
                fade = nil
                fadeTarget = nil
                fadeBuild?.cancel()
            }
            return
        }
        fadeTarget = leader
        fadeBuild?.cancel()
        fadeCount += 1
        let key = generation * 10_000 + 9_000 + fadeCount % 900
        let cup = generation
        fadeBuild = Task { [weak self] in
            let built = await Task.detached(priority: .userInitiated) {
                ArtOverlayFrame.crossfade(from: from, to: to, key: key)
            }.value
            guard let self, Task.isCancelled == false, cup == self.generation, self.fadeTarget == leader else { return }
            self.fadeTarget = nil
            self.shown = leader
            self.fade = built.map { ($0, 0) }
        }
    }

    // MARK: Debug

    #if DEBUG
    var debugRows: [(label: String, value: String)] {
        var rows: [(label: String, value: String)] = [
            ("Fill", "\(Int((engine.fill * 100).rounded())) %"),
            ("Lead", engine.leader.index.map { FreePourEngine.patterns[$0].displayName } ?? "–"),
        ]
        for (pattern, match) in zip(FreePourEngine.patterns, engine.liveMatches) {
            let units = String(format: "%.2f", match.units)
            rows.append((pattern.displayName, "\(units)\(match.isComplete ? " ✓" : "") · \(String(format: "%.1f", match.value))"))
        }
        return rows
    }
    #endif
}

/// The free pour's state as the screen's chrome shows it.
nonisolated struct FreePourHUD: Sendable, Equatable {
    var isFilling = true
    /// The fill is far enough that a lift ends it.
    var canStopFill = false
    var ending: FreePourEngine.Ending?

    init() {}

    init(_ engine: FreePourEngine) {
        isFilling = engine.phase == .fill
        canStopFill = engine.canStopFill
        if case .finished(let ending) = engine.phase { self.ending = ending }
    }
}
