//
//  PourResultCard.swift
//  Pourfect
//
//  Shown when a pour ends (DECISIONS "Pour end and result card"): the pattern (or
//  "Heart · unfinished"), the score with its band, mastery progress (and the mastery
//  moment), one tip, then **Pour again** (primary, largest) and **Save to Photos**. A
//  tutorial's card has no progress, one line saying it's practice, and **Again** / **Done**.
//

import SwiftUI

struct PourResultCard: View {
    let model: ResultCardModel
    let photoState: PhotoSaveState
    /// False until the cup's picture exists.
    let canSavePhoto: Bool
    var hapticsEnabled = true
    let pourAgain: () -> Void
    let saveToPhotos: () -> Void
    /// Closes the pour (a tutorial's **Done**).
    var done: () -> Void = {}

    var body: some View {
        // Fits as is at most sizes; scrolls at the largest Dynamic Type sizes.
        ViewThatFits(in: .vertical) {
            content
            ScrollView {
                content
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .brandCard(Brand.Radius.large)
        .shadow(color: .black.opacity(0.18), radius: 18, y: 6)
        .frame(maxWidth: 440)
        .padding(.horizontal, 16)
    }

    private var content: some View {
        VStack(spacing: 14) {
            summary
            PourResultActions(actions: model.actions, photoState: photoState, canSavePhoto: canSavePhoto,
                              pourAgain: pourAgain, saveToPhotos: saveToPhotos, done: done)
        }
        .padding(18)
    }

    private var summary: some View {
        VStack(spacing: 8) {
            // Serif only for a finished pattern's name.
            Text(model.title)
                .font(model.isRecognized ? .title2.bold() : .title3.bold())
                .fontDesign(model.isRecognized ? .serif : .default)
                .foregroundStyle(Brand.espresso)
                .multilineTextAlignment(.center)

            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(model.score, format: .number)
                    .font(.system(.largeTitle, design: .rounded).bold())
                    .monospacedDigit()
                Text(model.bandTitle)
                    .font(.headline)
                    .foregroundStyle(.secondary)
            }

            if let masteredLine = model.masteredLine {
                MasteryMoment(line: masteredLine, progressLine: model.progressLine, hapticsEnabled: hapticsEnabled)
                    .padding(.vertical, 2)
            } else if let progressLine = model.progressLine, let fractions = model.progressFractions {
                ResultProgressRow(line: progressLine, from: fractions.from, to: fractions.to)
            }

            Text(model.tip)
                .font(.callout)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            if let practiceLine = model.practiceLine {
                Text(practiceLine)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(model.accessibilitySummary)
    }
}

#Preview("Progress") {
    ZStack(alignment: .bottom) {
        Brand.background.ignoresSafeArea()
        PourResultCard(
            model: ResultCardModel(result: .previewHeart, outcome: nil),
            photoState: .idle, canSavePhoto: true, pourAgain: {}, saveToPhotos: {}
        )
    }
}

#Preview("Tutorial") {
    ZStack(alignment: .bottom) {
        Brand.background.ignoresSafeArea()
        PourResultCard(
            model: ResultCardModel(result: .previewHeart, outcome: nil, tutorial: .heart),
            photoState: .idle, canSavePhoto: true, pourAgain: {}, saveToPhotos: {}, done: {}
        )
    }
}

#Preview("Unfinished") {
    ZStack(alignment: .bottom) {
        Brand.background.ignoresSafeArea()
        PourResultCard(
            model: ResultCardModel(
                result: PourResult(
                    pattern: nil, closest: .monksHead, confidence: 0.3, score: 41,
                    breakdown: ScoreBreakdown(shape: 0, symmetry: 1, centering: 1, size: 0.4, definition: 0),
                    tip: PourTip(.stayOnGuide)
                ),
                outcome: nil
            ),
            photoState: .notAllowed, canSavePhoto: true, pourAgain: {}, saveToPhotos: {}
        )
    }
}

#if DEBUG
extension PourResult {
    static let previewHeart = PourResult(
        pattern: .heart, closest: .heart, confidence: 0.92, score: 82,
        breakdown: ScoreBreakdown(shape: 0.8, symmetry: 0.9, centering: 0.7, size: 1, definition: 1),
        tip: PourTip(.followGuide)
    )
}
#endif
