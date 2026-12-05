//
//  PourTip.swift
//  Pourfect
//
//  Exactly one tip per pour (`GuidedPourScore.tip(for:)` picks it): the biggest weakness,
//  turned into one concrete move to try with a real pitcher. Wording rules: plain and
//  neutral, an action to try next, never guilt or shame, never near-miss language
//  ("so close"), no exclamation marks.
//
//  Stored pours keep the tip's kind as a raw string and its text as shown, so a kind removed
//  later still reads back with the words the user saw.
//

nonisolated struct PourTip: Sendable, Equatable {
    enum Kind: String, Sendable, Equatable, CaseIterable {
        case evenWiggle, quickerCut
        case followGuide, stayOnGuide, stopBetweenMoves, stopFillSooner, realCup
        /// Free Home pour only: no guide on screen, so these don't mention one.
        case steadySpots, lessStray, pourTheMoves
    }

    var kind: Kind
    var text: String

    init(_ kind: Kind) {
        self.kind = kind
        text = Self.text(for: kind)
    }

    init(_ kind: Kind, text: String) {
        self.kind = kind
        self.text = text
    }

    /// A free pour whose base fill went past `pattern`'s band: names the pattern and how full
    /// to stop, since the free pour's gauge shows no band.
    static func stopFillSooner(for pattern: Pattern) -> PourTip {
        let band = PourChoreography.of(pattern).fillBand
        let level = band.lowerBound < 0.4 ? "about a third full"
            : band.lowerBound < 0.45 ? "a little under half full" : "about half full"
        return PourTip(.stopFillSooner,
                       text: "Stop the first pour a little earlier for \(pattern.withArticle), at \(level), so there's room to draw.")
    }

    static func text(for kind: Kind) -> String {
        switch kind {
        case .evenWiggle:
            "Keep the wiggle even on both sides of the centre line."
        case .quickerCut:
            "Cut faster and thinner: lift a little and draw through in one quick line."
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
        case .steadySpots:
            "Land each push on its spot and hold the stream still, then cut straight down the middle."
        case .lessStray:
            "Pour only during the moves. Milk poured between them lands as stray white and fills the cup."
        case .pourTheMoves:
            "Pour one pattern's moves in order. Its tutorial in the Gallery walks through them."
        }
    }
}
