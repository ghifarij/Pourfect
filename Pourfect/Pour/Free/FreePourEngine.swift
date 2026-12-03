//
//  FreePourEngine.swift
//  Pourfect
//
//  The free Home pour as pure value logic (DECISIONS "Free Home pour, Gallery tutorials,
//  9 patterns"). Nothing on screen names a pattern; the hand is read instead:
//
//  1. **Base fill.** As in the tutorial (tilt, pour high, lift), but with no band: lifting
//     ends the fill once the cup is at least `fillStopMinimum` full (the lowest band start of
//     any pattern), or the fill ends on its own at `fillLimit`. Lifting earlier is a pause.
//  2. **Drawing.** One `GuidedPourEngine` per pattern, judged `.free`, all starting from the
//     same fill stop and fed the same finger. Each judges the pour as if it were that
//     pattern's tutorial. The `leader` (best live match, `FreePourLeader`) decides what
//     shows: its art and its stream (milk it counts as off its moves is stray white).
//  3. **End** (`FreePourEndRule`): a lift after the leader's cut-through, the finger up for
//     `FreePourEndRule.liftTimeout` after drawing began, or a full cup.
//
//  The result (`FreePourVerdict`) takes the closest match, scored for that pattern.
//

import simd

nonisolated struct FreePourEngine: Sendable, Equatable {
    enum Phase: Sendable, Equatable {
        case fill
        case draw
        case finished(Ending)
    }

    enum Ending: Sendable, Equatable {
        /// The finger lifted after the leader's cut-through.
        case cutThrough
        /// The finger stayed up after drawing (a monk's head has no cut).
        case lifted
        /// The cup filled up.
        case cupFull
    }

    enum Event: Sendable, Equatable {
        /// The base fill ended (a lift once full enough, or the limit).
        case fillStopped
        /// A new pattern leads (nil: none yet).
        case leaderChanged(Pattern?)
        /// A move of the leading pattern was completed.
        case leaderMoveCompleted
        case finished(Ending)
    }

    struct Output: Sendable, Equatable {
        var stream: GuidedPourEngine.Stream = .none
        var events: [Event] = []
    }

    /// The patterns read, in catalog order (`candidates` follows it).
    static let patterns = Pattern.allCases
    /// Lifting ends the base fill from this fill on: the lowest band start of any pattern.
    static let fillStopMinimum: Float = patterns.map { PourChoreography.of($0).fillBand.lowerBound }.min() ?? 0.35
    /// The base fill ends on its own here: the highest limit of any pattern.
    static let fillLimit: Float = patterns.map { PourChoreography.of($0).fillLimit }.max() ?? 0.7

    private(set) var phase: Phase = .fill
    /// Share of the cup filled (0…1), as the cup shows it.
    private(set) var fill: Float = PourChoreography.espressoFill
    private(set) var fillStop: Float?
    /// One engine per pattern in `patterns` order, from the fill stop on.
    private(set) var candidates: [GuidedPourEngine] = []
    private(set) var leader = FreePourLeader()
    private(set) var endRule = FreePourEndRule()
    private var wasPressed = false

    init() {}

    var isFinished: Bool {
        if case .finished = phase { return true }
        return false
    }

    /// The fill is far enough that a lift ends it.
    var canStopFill: Bool { phase == .fill && fill >= Self.fillStopMinimum }

    /// The leading pattern's engine, once something has been drawn.
    var leadingEngine: GuidedPourEngine? { leader.index.map { candidates[$0] } }

    /// Live match per pattern, for the debug readout.
    var liveMatches: [FreePourLeader.Match] { candidates.map(FreePourLeader.Match.init) }

    // MARK: Step

    mutating func update(dt: Float, isPressed: Bool, impact: SIMD2<Float>) -> Output {
        var out = Output()
        defer { wasPressed = isPressed }
        switch phase {
        case .finished:
            break
        case .fill:
            updateFill(dt: dt, isPressed: isPressed, impact: impact, out: &out)
        case .draw:
            updateDraw(dt: dt, isPressed: isPressed, impact: impact, out: &out)
        }
        return out
    }

    private mutating func updateFill(dt: Float, isPressed: Bool, impact: SIMD2<Float>, out: inout Output) {
        if isPressed {
            fill += PourChoreography.fillFlowRate * dt / PourPhysics.cupCapacity
            out.stream = .fill
            if fill >= Self.fillLimit {
                fill = Self.fillLimit
                startDrawing(awaitingLift: true, out: &out)
            }
        } else if wasPressed, fill >= Self.fillStopMinimum {
            startDrawing(awaitingLift: false, out: &out)
        }
    }

    private mutating func startDrawing(awaitingLift: Bool, out: inout Output) {
        fillStop = fill
        candidates = Self.patterns.map { pattern in
            GuidedPourEngine(choreography: .of(pattern), judging: .free, fillStoppedAt: fill, awaitingLift: awaitingLift)
        }
        phase = .draw
        out.events.append(.fillStopped)
    }

    private mutating func updateDraw(dt: Float, isPressed: Bool, impact: SIMD2<Float>, out: inout Output) {
        var streams: [GuidedPourEngine.Stream] = []
        var completed: [Bool] = []
        streams.reserveCapacity(candidates.count)
        for i in candidates.indices {
            let output = candidates[i].update(dt: dt, isPressed: isPressed, impact: impact)
            streams.append(output.stream)
            completed.append(output.events.contains { if case .moveCompleted = $0 { true } else { false } })
        }
        let before = leader.index
        leader.update(dt: dt, matches: liveMatches)
        if leader.index != before { out.events.append(.leaderChanged(leader.index.map { Self.patterns[$0] })) }

        let shown = leader.index ?? 0
        out.stream = streams[shown]
        if let index = leader.index, completed[index] { out.events.append(.leaderMoveCompleted) }
        // The cup never empties: it shows the leader's fill, or more.
        fill = min(max(fill, candidates[shown].fill), 1)

        let lead = leadingEngine
        let cutDone = lead.map { $0.phase == .finished(.complete) && $0.moves.contains(where: \.isPullThrough) } ?? false
        if let ending = endRule.update(dt: dt, isPressed: isPressed, leaderCutDone: cutDone, cupFull: fill >= 1) {
            phase = .finished(ending)
            // The closest match wins: a matched pattern is what the cup shows at the end.
            if let verdict, verdict.isMatch, leader.index != verdict.index {
                leader.settle(on: verdict.index)
                out.events.append(.leaderChanged(verdict.pattern))
            }
            out.events.append(.finished(ending))
        }
    }

    /// The closest match and its score, once drawing has begun.
    var verdict: FreePourVerdict? {
        candidates.isEmpty ? nil : FreePourVerdict(candidates: candidates)
    }
}

/// When the free pour ends (DECISIONS "Free Home pour…": pour end).
nonisolated struct FreePourEndRule: Sendable, Equatable {
    /// Seconds the finger may stay up after drawing began before the pour ends. A monk's head
    /// has no cut, so this is how it ends; a pause shorter than this is just a pause.
    static let liftTimeout: Float = 2

    /// A press started during the drawing stage.
    private(set) var drawingBegan = false
    /// How long the finger has been up since drawing began (s).
    private(set) var liftedFor: Float = 0
    /// The finger has been up at least once since the drawing stage began.
    private var sawLift = false

    init() {}

    /// One step of the drawing stage. Returns how the pour ended, if it did.
    mutating func update(dt: Float, isPressed: Bool, leaderCutDone: Bool, cupFull: Bool) -> FreePourEngine.Ending? {
        if cupFull { return .cupFull }
        if isPressed {
            // A finger still down from the fill (stopped at its limit) isn't drawing yet.
            if sawLift { drawingBegan = true }
            liftedFor = 0
            return nil
        }
        sawLift = true
        guard drawingBegan else { return nil }
        if leaderCutDone { return .cutThrough }
        liftedFor += dt
        return liftedFor >= Self.liftTimeout ? .lifted : nil
    }
}
