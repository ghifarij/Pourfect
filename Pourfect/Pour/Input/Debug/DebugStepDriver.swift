//
//  DebugStepDriver.swift
//  Pourfect
//
//  DEBUG only. Calls `nextStep()` at the fixed physics rate from a display link, for the
//  input debug view. The real simulation has its own loop.
//

#if DEBUG
import QuartzCore

final class DebugStepDriver {
    /// Steps run per display frame at most, so a stall doesn't spiral.
    private let maxStepsPerFrame = 4
    private var link: CADisplayLink?
    private var lastTimestamp: CFTimeInterval?
    private var accumulator: Double = 0
    private weak var source: (any PourStepSource)?

    func start(_ source: any PourStepSource) {
        stop()
        self.source = source
        let link = CADisplayLink(target: DisplayLinkTarget(owner: self), selector: #selector(DisplayLinkTarget.tick(_:)))
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    func stop() {
        link?.invalidate()
        link = nil
        lastTimestamp = nil
        accumulator = 0
    }

    fileprivate func tick(_ link: CADisplayLink) {
        guard let source else { return stop() }
        if let last = lastTimestamp {
            accumulator += link.timestamp - last
        }
        lastTimestamp = link.timestamp
        var steps = 0
        while accumulator >= PourPhysics.stepDuration, steps < maxStepsPerFrame {
            _ = source.nextStep()
            accumulator -= PourPhysics.stepDuration
            steps += 1
        }
        if steps == maxStepsPerFrame { accumulator = 0 }
    }
}

/// Breaks the display link's strong reference to its target.
private final class DisplayLinkTarget: NSObject {
    weak var owner: DebugStepDriver?

    init(owner: DebugStepDriver) {
        self.owner = owner
    }

    @objc func tick(_ link: CADisplayLink) {
        guard let owner else { return link.invalidate() }
        owner.tick(link)
    }
}
#endif
