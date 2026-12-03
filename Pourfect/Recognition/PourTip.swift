//
//  PourTip.swift
//  Pourfect
//
//  Exactly one tip per pour: the biggest weakness, turned into one concrete move to try with
//  a real pitcher. Wording rules: plain and neutral, an action to try next, never guilt or
//  shame, never near-miss language ("so close"), no exclamation marks.
//

import simd

nonisolated struct PourTip: Sendable, Equatable {
    enum Kind: String, Sendable, Equatable, CaseIterable {
        case startLow
        case floatSooner
        case growLarger
        case keepInside
        case aimLeft, aimRight, startFurther, startCloser
        case straightLine, evenWiggle
        case addCut, quickerCut
        case pauseBetweenLayers, moreLayers, fewerLayers
        case moreLeaves, steadierRetreat
        case wingsThenHeart
        case swanNeck
        case stillDot
        case holdLonger
        // Guided pour.
        case followGuide, stayOnGuide, stopBetweenMoves, stopFillSooner, realCup
    }

    var kind: Kind
    var text: String

    init(_ kind: Kind) {
        self.kind = kind
        text = Self.text(for: kind)
    }

    static func text(for kind: Kind) -> String {
        switch kind {
        case .startLow:
            "Once the cup is half full, level it and bring the pitcher right down to the surface. That's when the white starts to show."
        case .floatSooner:
            "Bring the pitcher closer to the surface as soon as the cup is level, so the foam floats white instead of mixing in."
        case .growLarger:
            "Hold the low pour a little longer before the cut so the shape grows wider."
        case .keepInside:
            "Start the cut a little sooner so the shape stays clear of the rim."
        case .aimLeft:
            "Aim the stream a little more to the left, at the centre of the cup."
        case .aimRight:
            "Aim the stream a little more to the right, at the centre of the cup."
        case .startFurther:
            "Start the low pour a little further from you so the shape sits in the middle."
        case .startCloser:
            "Start the low pour a little closer to you so the shape sits in the middle."
        case .straightLine:
            "Keep the stream on one straight line from you to the far side, during the push and the cut."
        case .evenWiggle:
            "Keep the wiggle even on both sides of the centre line."
        case .addCut:
            "Finish with a cut: lift a little and draw a thin line straight through the middle."
        case .quickerCut:
            "Cut faster and thinner: lift a little and draw through in one quick line."
        case .pauseBetweenLayers:
            "Stop pouring completely between pushes so each layer gets its own edge."
        case .moreLayers:
            "Add another short push just behind the last one before you cut."
        case .fewerLayers:
            "Make each push a little longer and use fewer of them, so the layers stay clear."
        case .moreLeaves:
            "Wiggle a little faster and smaller while you move back, so more leaves form."
        case .steadierRetreat:
            "Move back slowly and steadily while you wiggle, so the leaves stack evenly."
        case .wingsThenHeart:
            "Keep the wiggle short, then push the heart right into the middle of it."
        case .swanNeck:
            "After the wing, draw the neck with a thin, steady stream, then push a small head at its end."
        case .stillDot:
            "Keep the stream in one spot and lift straight up at the end, so the dot stays round."
        case .holdLonger:
            "Hold the stream still a moment longer before you move, so the blob gets round first."
        case .followGuide:
            "Keep the stream right on the line, and slow down where it turns."
        case .stayOnGuide:
            "Keep the stream on the guide. Milk poured beside it lands as stray white and fills the cup."
        case .stopBetweenMoves:
            "Lift as soon as a push is done. Pouring on makes the blob spread past its layer."
        case .stopFillSooner:
            "Stop the first pour once the cup is about half full, so there's room left to draw."
        case .realCup:
            "Ready for a real cup: the same moves in the same order. Fill high, stop, then pour low and draw."
        }
    }

    /// Picks the tip for the largest weighted shortfall. Deterministic: ties go to the earlier
    /// component (shape, definition, size, centering, symmetry).
    static func select(pattern: Pattern?, closest: Pattern, breakdown b: ScoreBreakdown,
                       features f: ShapeFeatures, gestures g: GestureSummary) -> PourTip {
        guard f.coverage >= PatternRecognizer.minimumCoverage else { return PourTip(.startLow) }
        guard f.coverage <= PatternRecognizer.maximumCoverage else { return PourTip(.keepInside) }
        // In a haze no shape can be judged, so crisp foam comes first.
        if pattern == nil, b.definition < 0.5 { return PourTip(.floatSooner) }
        let w = ScoreBreakdown.weights
        let shortfalls: [(Float, Component)] = [
            (w.shape * (1 - b.shape), .shape),
            (w.definition * (1 - b.definition), .definition),
            (w.size * (1 - b.size), .size),
            (w.centering * (1 - b.centering), .centering),
            (w.symmetry * (1 - b.symmetry), .symmetry),
        ]
        var worst = shortfalls[0]
        for item in shortfalls.dropFirst() where item.0 > worst.0 + 1e-6 { worst = item }
        let target = pattern ?? closest
        switch worst.1 {
        case .shape: return shapeTip(for: target, features: f, gestures: g)
        case .definition: return PourTip(.floatSooner)
        case .size:
            return max(f.height, f.maxWidth) / 2 > 0.8 ? PourTip(.keepInside) : PourTip(.growLarger)
        case .centering:
            let c = f.centroid
            if abs(c.x) >= abs(c.y) { return PourTip(c.x > 0 ? .aimLeft : .aimRight) }
            return PourTip(c.y < 0 ? .startFurther : .startCloser)
        case .symmetry:
            return g.wiggleSwings >= 3 ? PourTip(.evenWiggle) : PourTip(.straightLine)
        }
    }

    private enum Component { case shape, definition, size, centering, symmetry }

    private static func shapeTip(for pattern: Pattern, features f: ShapeFeatures, gestures g: GestureSummary) -> PourTip {
        let needsCut = pattern != .monksHead
        if g.hasLog, needsCut, g.hasCut == false { return PourTip(.addCut) }
        // A cut slower than about 1 cup radius per second drags too much foam.
        let slowCut = g.hasCut && g.cutDuration > 0 && Double(g.cutLength) / g.cutDuration < 1.0
        switch pattern {
        case .monksHead:
            return PourTip(.stillDot)
        case .heart, .rippleHeart, .stackedHearts:
            if slowCut { return PourTip(.quickerCut) }
            if pattern == .rippleHeart, g.hasLog, g.wiggleSwings < 3 { return PourTip(.evenWiggle) }
            if pattern == .stackedHearts, g.hasLog, g.pauses < 2 { return PourTip(.pauseBetweenLayers) }
            return f.tipWidth > 0.35 && pattern != .stackedHearts ? PourTip(.quickerCut) : PourTip(.holdLonger)
        case .simpleTulip, .threeLayerTulip, .fiveLayerTulip:
            let needed = pattern == .simpleTulip ? 1 : (pattern == .threeLayerTulip ? 2 : 4)
            if g.hasLog, g.pauses < needed { return g.pushes > needed ? PourTip(.pauseBetweenLayers) : PourTip(.moreLayers) }
            if g.hasLog, g.pauses > needed { return PourTip(.fewerLayers) }
            return PourTip(.pauseBetweenLayers)
        case .rosetta:
            return g.hasLog && g.wiggleSwings < 8 ? PourTip(.moreLeaves) : PourTip(.steadierRetreat)
        case .wingedHeart:
            return PourTip(.wingsThenHeart)
        case .basicSwan:
            return PourTip(.swanNeck)
        }
    }
}
