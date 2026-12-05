//
//  GuidedPourEngine.swift
//  Pourfect
//
//  The two-stage pour as pure value logic (DECISIONS "Guided two-stage pour"):
//
//  1. **Base fill.** Press anywhere to pour high: the milk dives under the crema and the cup
//     fills. Lift once the fill is in the band (about half to two-thirds). Lifting earlier is
//     just a pause; pouring past the limit ends the fill on its own.
//  2. **Drawing.** The pattern's moves, one at a time. While the stream follows the current
//     move's guide (within its tolerance) the move advances and its art appears. Off the guide
//     the milk still pours: it lands as stray white where the stream is and fills the cup.
//     A move marked `liftBefore` starts only after the finger lifts; pouring on while it
//     waits is stray milk too (after a short grace for reaction time).
//
//  The drawing ends when the last move is done, or early when the cup is full.
//  Fill during the drawing follows the art's progress, so a slow, careful pour never runs
//  out of cup; only milk poured off the guide uses up the room.
//

import simd

nonisolated struct GuidedPourEngine: Sendable, Equatable {
    enum Phase: Sendable, Equatable {
        case fill
        /// Drawing move `index`.
        case draw(move: Int)
        case finished(Ending)
    }

    enum Ending: Sendable, Equatable {
        /// Every move done.
        case complete
        /// The cup filled up before the last move.
        case cupFull
    }

    /// What the stream is doing this step, for the simulation, haptics and stream visual.
    enum Stream: Sendable, Equatable {
        case none
        /// The high base-fill pour.
        case fill
        /// On the guide: drawing the art.
        case drawing
        /// Off the guide, or pouring on when a lift was due: stray white.
        case stray
    }

    enum Event: Sendable, Equatable {
        /// The fill entered the band: time to stop.
        case fillReachedBand
        /// The base fill ended (lift in the band, or the limit).
        case fillStopped
        case moveStarted(Int)
        case moveCompleted(Int)
        case finished(Ending)
    }

    struct Output: Sendable, Equatable {
        var stream: Stream = .none
        var events: [Event] = []
    }

    /// Seconds after a move ends during which off-guide pouring is not counted, so moving on
    /// (or reacting to "lift") takes a moment.
    static let grace: Float = 0.35
    /// How far ahead along a path the stream may be picked up (cup radii), so a zigzag's next
    /// swing isn't skipped by cutting across.
    static let lookahead: Float = 0.3
    /// Lifting within this distance of a path's end (cup radii) finishes the move.
    static let liftFinishSlack: Float = 0.12
    /// The first stretch of a path (cup radii) where the stream may linger before the move's
    /// timing starts.
    static let pathStartSlack: Float = 0.1

    let choreography: PourChoreography

    private(set) var phase: Phase = .fill
    /// Share of the cup filled (0…1).
    private(set) var fill: Float = PourChoreography.espressoFill
    /// Where the base fill stopped, once it has.
    private(set) var fillStop: Float?
    /// The current move's progress, 0…1.
    private(set) var moveProgress: Float = 0
    /// The current move is waiting for the finger to lift.
    private(set) var awaitingLift = false
    /// The current move has had its first on-guide sample.
    private(set) var moveStarted = false
    private(set) var stats = GuidedPourStats()

    private var wasPressed = false
    private var graceLeft: Float = 0
    /// Distance along the current path reached so far (cup radii).
    private var pathReached: Float = 0
    private var moveTime: Float = 0
    /// When, and how far along, the stream last sat at the path's start: the cut's speed is
    /// timed from there, so a pause at the start (or a push sitting on it) isn't counted.
    private var pathStartTime: Float?
    private var pathStartAlong: Float = 0

    init(choreography: PourChoreography) {
        self.choreography = choreography
    }

    var moves: [PourMove] { choreography.moves }

    var currentMoveIndex: Int? {
        if case .draw(let index) = phase { return index }
        return nil
    }

    var currentMove: PourMove? { currentMoveIndex.map { moves[$0] } }

    var isFinished: Bool {
        if case .finished = phase { return true }
        return false
    }

    /// Moves fully poured.
    var completedMoves: Int {
        switch phase {
        case .fill: 0
        case .draw(let index): index
        case .finished(let ending): ending == .complete ? moves.count : stats.completedMoves
        }
    }

    /// The fill is in the band: lifting now ends the base fill.
    var isFillInBand: Bool { phase == .fill && fill >= choreography.fillBand.lowerBound }

    /// Where the stream should be now: the anchor of a push, the next point along a path.
    var target: SIMD2<Float>? {
        guard let move = currentMove else { return nil }
        if awaitingLift || moveStarted == false { return move.start }
        return GuidedPath(points: move.path).point(at: pathReached)
    }

    // MARK: Step

    mutating func update(dt: Float, isPressed: Bool, impact: SIMD2<Float>) -> Output {
        var out = Output()
        defer { wasPressed = isPressed }
        graceLeft = max(graceLeft - dt, 0)

        switch phase {
        case .finished:
            return out
        case .fill:
            updateFill(dt: dt, isPressed: isPressed, out: &out)
        case .draw(let index):
            updateDraw(index, dt: dt, isPressed: isPressed, impact: impact, out: &out)
        }
        return out
    }

    private mutating func updateFill(dt: Float, isPressed: Bool, out: inout Output) {
        let band = choreography.fillBand
        if isPressed {
            let before = fill
            fill += PourChoreography.fillFlowRate * dt / PourPhysics.cupCapacity
            out.stream = .fill
            if before < band.lowerBound, fill >= band.lowerBound { out.events.append(.fillReachedBand) }
            if fill >= choreography.fillLimit {
                fill = choreography.fillLimit
                endFill(awaitingLift: true, out: &out)
            }
        } else if wasPressed, fill >= band.lowerBound {
            endFill(awaitingLift: false, out: &out)
        }
    }

    private mutating func endFill(awaitingLift: Bool, out: inout Output) {
        fillStop = fill
        out.events.append(.fillStopped)
        beginMove(0, awaitingLift: awaitingLift, out: &out)
        graceLeft = Self.grace
    }

    private mutating func beginMove(_ index: Int, awaitingLift: Bool, out: inout Output) {
        phase = .draw(move: index)
        moveProgress = 0
        pathReached = 0
        moveTime = 0
        pathStartTime = nil
        pathStartAlong = 0
        moveStarted = false
        self.awaitingLift = awaitingLift
        out.events.append(.moveStarted(index))
    }

    private mutating func updateDraw(_ index: Int, dt: Float, isPressed: Bool, impact: SIMD2<Float>, out: inout Output) {
        let move = moves[index]
        moveTime += dt
        if awaitingLift {
            if isPressed {
                pourStray(dt: dt, out: &out, waitingForLift: true)
            } else {
                awaitingLift = false
            }
            checkCupFull(out: &out)
            return
        }
        guard isPressed else {
            if wasPressed, moveStarted { finishOnLift(index, out: &out) }
            return
        }

        var onGuide = false
        switch move.kind {
        case .push(let anchor, let duration):
            let distance = simd_distance(impact, anchor)
            let tolerance = move.tolerance
            if distance <= tolerance {
                onGuide = true
                moveStarted = true
                moveProgress = min(moveProgress + dt / duration, 1)
                stats.addDeviation(distance / tolerance, weight: dt)
            }
        case .wiggle, .draw, .pullThrough:
            onGuide = followPath(move, impact: impact)
        }

        if onGuide {
            out.stream = .drawing
        } else if graceLeft > 0 {
            out.stream = .drawing
        } else {
            pourStray(dt: dt, out: &out, waitingForLift: false)
        }

        if moveProgress >= 1 {
            completeMove(index, out: &out)
        }
        updateDrawingFill()
        checkCupFull(out: &out)
    }

    /// The finger just lifted during move `index`.
    private mutating func finishOnLift(_ index: Int, out: inout Output) {
        let move = moves[index]
        // A path ends with a lift: lifting close to its end finishes it, as a real cut-through
        // ends with the pitcher rising just short of the far side. A push is done only by time.
        guard move.isPush == false else { return }
        let length = GuidedPath(points: move.path).length
        guard length - pathReached <= Self.liftFinishSlack else { return }
        moveProgress = 1
        completeMove(index, out: &out)
        updateDrawingFill()
    }

    /// Follows a path (a tutorial wiggle, a curve, the cut). Returns whether the stream is on it.
    private mutating func followPath(_ move: PourMove, impact: SIMD2<Float>) -> Bool {
        let path = GuidedPath(points: move.path)
        let window = (pathReached - 0.05)...(pathReached + Self.lookahead)
        let nearest = path.nearest(to: impact, within: window)
        guard nearest.distance <= move.tolerance else { return false }
        moveStarted = true
        let advance = max(nearest.along - pathReached, 0)
        if advance > 0 {
            stats.addDeviation(nearest.distance / move.tolerance, weight: advance)
            pathReached = nearest.along
        }
        if pathReached <= Self.pathStartSlack {
            pathStartTime = moveTime
            pathStartAlong = pathReached
        }
        // The last bit of a path counts as done once the stream is close to its end.
        let done = pathReached >= path.length - 0.04
        moveProgress = done ? 1 : pathReached / max(path.length, 1e-4)
        return true
    }

    private mutating func completeMove(_ index: Int, out: inout Output) {
        let move = moves[index]
        if move.isPullThrough, let start = pathStartTime {
            let covered = max(pathReached - pathStartAlong, 0)
            stats.cutSpeed = covered / max(moveTime - start, 1e-3)
        }
        stats.completedMoves = index + 1
        out.events.append(.moveCompleted(index))
        graceLeft = Self.grace
        let next = index + 1
        if next < moves.count {
            beginMove(next, awaitingLift: moves[next].liftBefore, out: &out)
        } else {
            moveProgress = 1
            finish(.complete, out: &out)
        }
    }

    private mutating func pourStray(dt: Float, out: inout Output, waitingForLift: Bool) {
        out.stream = .stray
        guard graceLeft <= 0 else { return }
        let volume = PourChoreography.strayFlowRate * dt
        stats.strayVolume += volume
        if waitingForLift { stats.overpourVolume += volume }
        fill += volume / PourPhysics.cupCapacity
    }

    /// The art's share of the remaining cup, plus whatever went off the guide.
    private mutating func updateDrawingFill() {
        guard let fillStop else { return }
        let shares = moves.map(\.volumeShare)
        let total = max(shares.reduce(0, +), 1e-6)
        let done = shares.prefix(stats.completedMoves).reduce(0, +)
        let current = currentMoveIndex.map { shares[$0] * moveProgress } ?? 0
        let art = (done + current) / total
        let room = max(PourChoreography.drawingEndFill - fillStop, 0)
        fill = max(fill, fillStop + room * art + stats.strayVolume / PourPhysics.cupCapacity)
    }

    private mutating func checkCupFull(out: inout Output) {
        guard isFinished == false, fill >= 1 else { return }
        fill = 1
        finish(.cupFull, out: &out)
    }

    private mutating func finish(_ ending: Ending, out: inout Output) {
        phase = .finished(ending)
        awaitingLift = false
        out.events.append(.finished(ending))
    }
}

/// What the pour did, for the score and tip.
nonisolated struct GuidedPourStats: Sendable, Equatable {
    /// Σ (deviation / tolerance) · weight over on-guide drawing.
    private(set) var deviationSum: Float = 0
    private(set) var deviationWeight: Float = 0
    /// Milk poured off the guide (mL).
    var strayVolume: Float = 0
    /// Of that, poured while a lift was due (mL).
    var overpourVolume: Float = 0
    var completedMoves = 0
    /// Speed of the pull-through (cup radii/s), once one is done.
    var cutSpeed: Float?

    /// Mean distance from the guide as a share of the tolerance (0 = on the line, 1 = edge).
    var meanDeviation: Float { deviationWeight > 0 ? deviationSum / deviationWeight : 1 }

    mutating func addDeviation(_ relative: Float, weight: Float) {
        deviationSum += min(relative, 1) * weight
        deviationWeight += weight
    }
}

/// A polyline with distances along it.
nonisolated struct GuidedPath: Sendable, Equatable {
    let points: [SIMD2<Float>]
    /// Distance from the start to each point.
    let cumulative: [Float]

    init(points: [SIMD2<Float>]) {
        self.points = points
        var lengths: [Float] = [0]
        for i in 1..<max(points.count, 1) {
            lengths.append(lengths[i - 1] + simd_distance(points[i - 1], points[i]))
        }
        cumulative = lengths
    }

    var length: Float { cumulative.last ?? 0 }

    func point(at distance: Float) -> SIMD2<Float> {
        guard points.count > 1 else { return points.first ?? .zero }
        let d = min(max(distance, 0), length)
        for i in 1..<points.count where cumulative[i] >= d {
            let span = cumulative[i] - cumulative[i - 1]
            let t = span > 0 ? (d - cumulative[i - 1]) / span : 0
            return points[i - 1] + (points[i] - points[i - 1]) * t
        }
        return points[points.count - 1]
    }

    /// The closest point to `p` whose distance along the path lies in `window`.
    func nearest(to p: SIMD2<Float>, within window: ClosedRange<Float>? = nil) -> (distance: Float, along: Float) {
        guard points.count > 1 else { return (simd_distance(p, points.first ?? .zero), 0) }
        let lower = max(window?.lowerBound ?? 0, 0)
        let upper = min(window?.upperBound ?? length, length)
        var best: (distance: Float, along: Float) = (.greatestFiniteMagnitude, lower)
        for i in 1..<points.count {
            let a = cumulative[i - 1], b = cumulative[i]
            guard b >= lower, a <= upper, b > a else { continue }
            let start = points[i - 1], end = points[i]
            let axis = end - start
            let span = b - a
            var t = simd_dot(p - start, axis) / (span * span)
            // Keep within this segment and within the window.
            t = min(max(t, (lower - a) / span, 0), min((upper - a) / span, 1))
            let q = start + axis * t
            let distance = simd_distance(p, q)
            if distance < best.distance { best = (distance, a + span * t) }
        }
        return best
    }
}
