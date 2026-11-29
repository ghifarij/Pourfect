//
//  GestureLoggerTests.swift
//  PourfectTests
//
//  Synthetic per-step traces through the tokenizer.
//

import Foundation
import Testing
@testable import Pourfect

/// Feeds the logger one sample per fixed step.
private struct LoggerTrace {
    var logger = GestureLogger()
    var time: Double = 0
    var signals: [GestureSignals] = []
    var lastImpact: SIMD2<Float> = .zero

    var tokens: [GestureToken] { logger.log.tokens }

    mutating func run(
        seconds: Double,
        pressed: Bool = true,
        lowness: Float = 1,
        tiltDegrees: Float = 0,
        cutAmount: Float = 0,
        full: Bool = false,
        impact: (Double) -> SIMD2<Float> = { _ in .zero }
    ) {
        let start = time
        for _ in 0..<Int((seconds / PourPhysics.stepDuration).rounded()) {
            lastImpact = impact(time - start)
            signals.append(logger.update(GestureSample(
                time: time, isPressed: pressed, lowness: lowness,
                tiltAngle: tiltDegrees * .pi / 180, impact: lastImpact,
                cutAmount: cutAmount, isFull: full
            )))
            time += PourPhysics.stepDuration
        }
    }
}

struct GestureLoggerTests {
    @Test func wiggleTraceGivesWiggleTimesN() throws {
        var trace = LoggerTrace()
        // 4 Hz side to side, ±0.15 cup radii, for 2 s: 8 swings each way.
        trace.run(seconds: 2) { t in SIMD2(0.15 * Float(sin(2 * .pi * 4 * t)), 0) }
        trace.run(seconds: 1)
        trace.run(seconds: 0.1, pressed: false)

        let wiggle = try #require(trace.tokens.first)
        guard case .wiggle(let count) = wiggle else {
            Issue.record("Expected a wiggle first, got \(trace.logger.log.summary)")
            return
        }
        #expect((14...16).contains(count))
        #expect(Array(trace.tokens.dropFirst()) == [.push, .lift])
        #expect(trace.signals.count(where: \.wiggleReversal) == count)
    }

    @Test func touchJitterIsNotAWiggle() {
        var trace = LoggerTrace()
        trace.run(seconds: 2) { t in SIMD2(0.01 * Float(sin(2 * .pi * 6 * t)), 0) }
        trace.run(seconds: 0.1, pressed: false)
        #expect(trace.tokens == [.push, .lift])
    }

    @Test func tulipStackIsPushPausePush() {
        var trace = LoggerTrace()
        for _ in 0..<3 {
            trace.run(seconds: 0.8)
            trace.run(seconds: 0.3, pressed: false)
        }
        trace.run(seconds: 0.8)
        trace.run(seconds: 0.3, cutAmount: 1)
        trace.run(seconds: 0.1, pressed: false)
        #expect(trace.tokens == [.push, .pause, .push, .pause, .push, .pause, .push, .cutThrough, .lift])
        #expect(trace.signals.count(where: \.cutThroughBegan) == 1)
    }

    @Test func pauseRecordsHowLongTheStreamStopped() throws {
        var trace = LoggerTrace()
        trace.run(seconds: 0.5)
        trace.run(seconds: 0.4, pressed: false)
        trace.run(seconds: 0.5)
        let pause = try #require(trace.logger.log.events.first { $0.token == .pause })
        #expect(abs(pause.duration - 0.4) < 0.02)
    }

    @Test func highFillThenLevelThenLowPour() {
        var trace = LoggerTrace()
        trace.run(seconds: 0.1, pressed: false, lowness: 0, tiltDegrees: 40)
        trace.run(seconds: 2, lowness: 0, tiltDegrees: 40)
        trace.run(seconds: 0.5, lowness: 0.2, tiltDegrees: 10)
        trace.run(seconds: 1, lowness: 1, tiltDegrees: 10)
        trace.run(seconds: 0.1, pressed: false, tiltDegrees: 10)
        #expect(trace.tokens == [.highFill, .level, .push, .lift])
    }

    @Test func fullEndsTheLog() {
        var trace = LoggerTrace()
        trace.run(seconds: 1)
        trace.run(seconds: 0.1, full: true)
        trace.run(seconds: 0.5, pressed: false)
        #expect(trace.tokens == [.push, .full])
    }

    @Test func eventsCarryTimesAndPath() throws {
        var trace = LoggerTrace()
        trace.run(seconds: 1) { t in SIMD2(0, Float(t) * 0.5) }   // slow drift forward
        trace.run(seconds: 0.1, pressed: false)
        let push = try #require(trace.logger.log.events.first)
        #expect(push.token == .push)
        #expect(push.start == 0)
        #expect(abs(push.duration - 1) < 0.02)
        #expect(abs(push.pathLength - 0.5) < 0.02)
        #expect(abs(push.drift.y - 0.5) < 0.02)
    }

    @Test func summaryReadsLikeTheResearchNotation() {
        var log = GestureLog()
        log.insert(GestureEvent(token: .highFill, start: 0))
        log.insert(GestureEvent(token: .wiggle(count: 6), start: 2))
        log.insert(GestureEvent(token: .level, start: 1))
        #expect(log.summary == "highFill level wiggle×6")
    }
}

struct ZigzagDetectorTests {
    @Test func countsDirectionChangesBeyondTheThreshold() {
        var detector = ZigzagDetector(threshold: 0.05)
        detector.reset(at: 0)
        let path: [Float] = [0, 0.1, 0.2, 0.17, 0.1, 0, -0.1, -0.08, 0.0, 0.03]
        let reversals = path.count(where: { detector.update($0) })
        #expect(reversals == 2)
    }

    @Test func smallWobblesAreIgnored() {
        var detector = ZigzagDetector(threshold: 0.05)
        detector.reset(at: 0)
        let path: [Float] = [0, 0.02, -0.02, 0.03, -0.01, 0.02]
        #expect(path.contains(where: { detector.update($0) }) == false)
    }
}
