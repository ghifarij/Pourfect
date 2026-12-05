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
//  **Judging.** A tutorial (`.tutorial`) judges the hand against guides on screen. The free
//  Home pour (`.free`, DECISIONS "Free Home pour, Gallery tutorials, 9 patterns") runs one
//  engine per pattern on the same finger, with no guides shown, so it reads the hand more
//  loosely: wider tolerances, wiggles counted by their swings rather than traced, a push or
//  wiggle that is mostly done hands over to the next move when the hand does, and milk poured
//  after the last move is stray. The base fill is shared, so a free engine starts at its first
//  move (`init(choreography:judging:fillStoppedAt:awaitingLift:)`).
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

    /// How the hand is read.
    enum Judging: Sendable, Equatable {
        /// Gallery tutorial: guides on screen, followed exactly.
        case tutorial
        /// Free Home pour: no guides, read loosely (see the file header).
        case free
    }

    /// Free pour: tolerances are this many times the tutorial's, as nothing on screen shows
    /// where to pour.
    static let freeToleranceScale: Float = 1.5
    /// Free pour: lifting within this distance of a path's end (cup radii) finishes it.
    static let freeLiftFinishSlack: Float = 0.3
    /// Free pour: a push held for at least this share of its time is done when the hand
    /// lifts or moves on to the next move.
    static let freePushMinShare: Float = 0.6
    /// Free pour: share of a wiggle's guide swings that must be poured (at least `freeMinSwings`).
    static let freeSwingShare: Float = 0.6
    static let freeMinSwings = 3
    /// Free pour: a side-to-side turn counts as a swing once the stream has come back this far
    /// (cup radii), so a trembling finger isn't a wiggle.
    static let freeSwingTravel: Float = 0.06
    /// Free pour: a wiggle that is mostly done hands over to the next move once no swing has
    /// turned for this long (s).
    static let freeWiggleSettle: Float = 0.4
    /// Free pour: swings count only as one unbroken run, each turn within this long of the
    /// last (s), all inside the wiggle's band. Sweeps across the cup aren't a wiggle.
    static let freeSwingMaxGap: Float = 0.8

    let choreography: PourChoreography
    let judging: Judging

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
    /// Free pour: where along the path the stream was first picked up.
    private var pickupAlong: Float?
    /// Free pour: the last pressed sample was on the current move's guide.
    private var lastSampleOnGuide = false
    /// Free pour, wiggles: the longest unbroken run of swings so far, the current run, the
    /// current side-to-side direction (±1, 0 before the first), its furthest point (nil when
    /// the run starts over), and the time since the last turn.
    private(set) var swings = 0
    private var runSwings = 0
    private var swingDirection: Float = 0
    private var swingExtreme: Float?
    private var sinceSwing: Float = 0

    init(choreography: PourChoreography, judging: Judging = .tutorial) {
        self.choreography = choreography
        self.judging = judging
    }

    /// An engine that starts at the first move, the base fill already poured to `fill`
    /// (the free pour shares one fill across every pattern). `awaitingLift` when the finger is
    /// still down because the fill ended at its limit.
    init(choreography: PourChoreography, judging: Judging, fillStoppedAt fill: Float, awaitingLift: Bool) {
        self.init(choreography: choreography, judging: judging)
        self.fill = fill
        fillStop = fill
        wasPressed = awaitingLift
        var out = Output()
        beginMove(0, awaitingLift: awaitingLift, out: &out)
        graceLeft = Self.grace
    }

    private var isFree: Bool { judging == .free }

    /// The move's tolerance under this judging (cup radii).
    func tolerance(of move: PourMove) -> Float {
        isFree ? move.tolerance * Self.freeToleranceScale : move.tolerance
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
        case .finished(let ending):
            // A free pour goes on until it ends: milk after the last move is stray.
            if isFree, ending == .complete, isPressed { pourStray(dt: dt, out: &out, waitingForLift: false) }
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
        pickupAlong = nil
        lastSampleOnGuide = false
        swings = 0
        runSwings = 0
        swingDirection = 0
        swingExtreme = nil
        sinceSwing = 0
        moveStarted = false
        self.awaitingLift = awaitingLift
        out.events.append(.moveStarted(index))
    }

    private mutating func updateDraw(_ index: Int, dt: Float, isPressed: Bool, impact: SIMD2<Float>, out: inout Output) {
        let move = moves[index]
        moveTime += dt
        sinceSwing += dt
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

        // Free pour: a move that is mostly done hands over when the hand moves on to the next.
        if isFree, handOver(from: index, impact: impact, out: &out) {
            out.stream = .drawing
            updateDrawingFill()
            checkCupFull(out: &out)
            return
        }

        var onGuide = false
        switch move.kind {
        case .push(let anchor, let duration):
            let distance = simd_distance(impact, anchor)
            let tolerance = self.tolerance(of: move)
            if distance <= tolerance {
                onGuide = true
                moveStarted = true
                moveProgress = min(moveProgress + dt / duration, 1)
                stats.addDeviation(distance / tolerance, weight: dt)
            }
        case .wiggle where isFree:
            onGuide = followSwings(move, impact: impact)
            if onGuide == false { breakSwingRun() }
        case .wiggle, .draw, .pullThrough:
            onGuide = followPath(move, impact: impact)
            if onGuide == false, isFree, move.isPullThrough { restartCut() }
        }
        lastSampleOnGuide = onGuide

        if onGuide {
            out.stream = .drawing
        } else if graceLeft > 0 {
            out.stream = .drawing
        } else {
            pourStray(dt: dt, out: &out, waitingForLift: false)
        }

        if moveProgress >= 1, waitsForLiftWhenDone(index) == false {
            completeMove(index, out: &out)
        }
        updateDrawingFill()
        checkCupFull(out: &out)
    }

    /// Free pour: a wiggle done before a move that starts with a lift stays open until the
    /// lift, so wiggling on a little longer isn't stray milk.
    private func waitsForLiftWhenDone(_ index: Int) -> Bool {
        guard isFree, case .wiggle = moves[index].kind, index + 1 < moves.count else { return false }
        return moves[index + 1].liftBefore
    }

    /// The finger just lifted during move `index`.
    private mutating func finishOnLift(_ index: Int, out: inout Output) {
        let move = moves[index]
        switch move.kind {
        case .push(_, let duration):
            // Free pour: a push held long enough is done when the hand lifts.
            guard isFree, lastSampleOnGuide, moveProgress >= Self.freePushMinShare else { return }
            stats.addDeviation(1, weight: duration * (1 - moveProgress))
        case .wiggle where isFree:
            guard wiggleMostlyDone(move) else { return }
            recordWiggleShortfall(move)
        case .wiggle, .draw, .pullThrough:
            // A path ends with a lift: lifting close to its end finishes it, as a real cut-through
            // ends with the pitcher rising just short of the far side.
            let length = GuidedPath(points: move.path).length
            let slack = isFree ? Self.freeLiftFinishSlack : Self.liftFinishSlack
            guard length - pathReached <= slack else {
                if isFree, move.isPullThrough { restartCut() }
                return
            }
        }
        moveProgress = 1
        completeMove(index, out: &out)
        updateDrawingFill()
    }

    // MARK: Free pour

    /// Free pour: when move `index` is mostly done, the next one needs no lift, and the stream
    /// has left this move for the next one's guide, this move ends and the next starts here.
    private mutating func handOver(from index: Int, impact: SIMD2<Float>, out: inout Output) -> Bool {
        let nextIndex = index + 1
        guard nextIndex < moves.count, moves[nextIndex].liftBefore == false else { return false }
        let move = moves[index]
        switch move.kind {
        case .push(let anchor, let duration):
            guard moveProgress >= Self.freePushMinShare, moveProgress < 1,
                  simd_distance(impact, anchor) > tolerance(of: move),
                  let pickup = pickUp(moves[nextIndex], at: impact) else { return false }
            stats.addDeviation(1, weight: duration * (1 - moveProgress))
            moveProgress = 1
            completeMove(index, out: &out)
            startNext(at: pickup)
            return true
        case .wiggle:
            guard moveProgress < 1, wiggleMostlyDone(move), sinceSwing >= Self.freeWiggleSettle,
                  let pickup = pickUp(moves[nextIndex], at: impact) else { return false }
            recordWiggleShortfall(move)
            moveProgress = 1
            completeMove(index, out: &out)
            startNext(at: pickup)
            return true
        case .draw, .pullThrough:
            return false
        }
    }

    /// Where on `move`'s guide the stream at `impact` would pick it up: 0 for a push it sits
    /// on, the distance along for a path within its first half; nil when it's off the guide.
    private func pickUp(_ move: PourMove, at impact: SIMD2<Float>) -> Float? {
        let tolerance = self.tolerance(of: move)
        if case .push(let anchor, _) = move.kind {
            return simd_distance(impact, anchor) <= tolerance ? 0 : nil
        }
        let path = GuidedPath(points: move.path)
        let nearest = path.nearest(to: impact, within: 0...(path.length / 2))
        return nearest.distance <= tolerance ? nearest.along : nil
    }

    /// The move just begun starts with the stream already on it, `along` its path.
    private mutating func startNext(at along: Float) {
        guard let move = currentMove, move.isPush == false else { return }
        moveStarted = true
        lastSampleOnGuide = true
        pathReached = along
        pickupAlong = along
        pathStartTime = moveTime
        pathStartAlong = along
    }

    /// Follows a path (a tutorial wiggle, a curve, the cut). Returns whether the stream is on it.
    private mutating func followPath(_ move: PourMove, impact: SIMD2<Float>) -> Bool {
        let path = GuidedPath(points: move.path)
        let window = (pathReached - 0.05)...(pathReached + Self.lookahead)
        let nearest = path.nearest(to: impact, within: window)
        guard nearest.distance <= tolerance(of: move) else { return false }
        moveStarted = true
        if isFree, pickupAlong == nil {
            // No guide shows where to start: the move starts wherever the stream joins it.
            pickupAlong = nearest.along
            pathReached = nearest.along
        }
        let advance = max(nearest.along - pathReached, 0)
        if advance > 0 {
            stats.addDeviation(nearest.distance / tolerance(of: move), weight: advance)
            pathReached = nearest.along
        }
        let base = pickupAlong ?? 0
        if pathReached <= base + Self.pathStartSlack {
            pathStartTime = moveTime
            pathStartAlong = pathReached
        }
        // The last bit of a path counts as done once the stream is close to its end.
        let done = pathReached >= path.length - 0.04
        moveProgress = done ? 1 : (pathReached - base) / max(path.length - base, 1e-4)
        return true
    }

    /// Free pour: a wiggle is read by its swings and by travel along its centre line, not by
    /// tracing the zigzag (with no guide on screen, nobody can keep in step with it).
    /// Returns whether the stream is within the wiggle's band.
    private mutating func followSwings(_ move: PourMove, impact: SIMD2<Float>) -> Bool {
        let shape = WiggleShape(move)
        let tolerance = self.tolerance(of: move)
        let (along, lateral) = shape.project(impact)
        let outside = max(-along, along - shape.length, 0)
        guard outside <= tolerance, abs(lateral) <= shape.maxHalfWidth + tolerance,
              along <= pathReached + Self.lookahead else { return false }
        moveStarted = true
        pathReached = max(pathReached, min(max(along, 0), shape.length))
        guard let extreme = swingExtreme else {
            swingExtreme = lateral
            return true
        }
        if swingDirection == 0 {
            if abs(lateral - extreme) >= Self.freeSwingTravel {
                swingDirection = lateral > extreme ? 1 : -1
                swingExtreme = lateral
            }
        } else if (lateral - extreme) * swingDirection > 0 {
            swingExtreme = lateral
        } else if (extreme - lateral) * swingDirection >= Self.freeSwingTravel {
            // A turn: one swing done. Its width against the guide's is the trace.
            if runSwings > 0, sinceSwing > Self.freeSwingMaxGap { runSwings = 0 }
            let half = shape.halfWidth(at: pathReached)
            runSwings += 1
            swings = max(swings, runSwings)
            stats.addDeviation(abs(abs(extreme) - half) / tolerance, weight: 2 * half)
            swingDirection = -swingDirection
            swingExtreme = lateral
            sinceSwing = 0
        }
        // The art never takes back what it showed.
        moveProgress = max(moveProgress, wiggleProgress(move))
        return true
    }

    /// Free pour: the stream left the wiggle's band, so the next swing starts a new run.
    private mutating func breakSwingRun() {
        runSwings = 0
        swingDirection = 0
        swingExtreme = nil
    }

    /// Free pour: a cut is one unbroken line. Leaving it, or lifting short of its end, starts
    /// it over from wherever the stream next joins it.
    private mutating func restartCut() {
        guard moveStarted, moveProgress < 1 else { return }
        pickupAlong = nil
        pathReached = 0
        pathStartTime = nil
        pathStartAlong = 0
        moveProgress = 0
        moveStarted = false
    }

    /// Swings needed for a free wiggle.
    static func requiredSwings(_ move: PourMove) -> Int {
        let guideSwings = max(move.path.count - 2, 0)
        return max(freeMinSwings, Int((Float(guideSwings) * freeSwingShare).rounded()))
    }

    private func wiggleProgress(_ move: PourMove) -> Float {
        let shape = WiggleShape(move)
        let swingShare = min(Float(swings) / Float(Self.requiredSwings(move)), 1)
        let travel: Float
        if shape.length <= tolerance(of: move) || pathReached >= shape.length - 0.04 {
            travel = 1
        } else {
            travel = pathReached / shape.length
        }
        return min(swingShare, travel)
    }

    /// Enough swings, and close enough to the wiggle's end.
    private func wiggleMostlyDone(_ move: PourMove) -> Bool {
        let shape = WiggleShape(move)
        guard swings >= Self.requiredSwings(move) else { return false }
        return shape.length <= tolerance(of: move) || shape.length - pathReached <= Self.freeLiftFinishSlack
    }

    /// The part of a wiggle's travel left out counts as off the guide.
    private mutating func recordWiggleShortfall(_ move: PourMove) {
        let shape = WiggleShape(move)
        guard shape.length > tolerance(of: move) else { return }
        let short = max(shape.length - pathReached, 0)
        if short > 0 { stats.addDeviation(1, weight: short) }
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

/// A wiggle's zigzag seen as its centre line and widths, for reading a free wiggle.
nonisolated struct WiggleShape: Sendable, Equatable {
    let start: SIMD2<Float>
    /// Unit direction from the wiggle's start to its end.
    let direction: SIMD2<Float>
    let length: Float
    /// Half-width of the first and last swing (cup radii).
    let startHalfWidth: Float
    let endHalfWidth: Float

    init(_ move: PourMove) {
        let points = move.path
        start = move.start
        let axis = move.end - move.start
        length = simd_length(axis)
        direction = length > 1e-4 ? axis / length : SIMD2(0, 1)
        let first = points.count > 2 ? points[1] : move.start
        let last = points.count > 2 ? points[points.count - 2] : move.end
        let dir = direction, origin = start
        func side(_ p: SIMD2<Float>) -> Float {
            let o = p - origin
            return abs(dir.x * o.y - dir.y * o.x)
        }
        startHalfWidth = side(first)
        endHalfWidth = side(last)
    }

    var maxHalfWidth: Float { max(startHalfWidth, endHalfWidth) }

    /// Half-width at `along` the centre line, tapering from the first swing to the last.
    func halfWidth(at along: Float) -> Float {
        let t = length > 1e-4 ? min(max(along / length, 0), 1) : 0
        return startHalfWidth + (endHalfWidth - startHalfWidth) * t
    }

    /// Distance along the centre line, and signed distance to its side (+ = left of travel).
    func project(_ p: SIMD2<Float>) -> (along: Float, lateral: Float) {
        let o = p - start
        return (simd_dot(o, direction), direction.x * o.y - direction.y * o.x)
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
