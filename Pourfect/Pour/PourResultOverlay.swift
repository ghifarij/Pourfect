//
//  PourResultOverlay.swift
//  Pourfect
//
//  Minimal result shown when a pour ends: the pattern (or "Unrecognized — closest to X"),
//  the score, one tip, and Pour again. The full result card comes in step 3.
//

import SwiftUI

struct PourResultOverlay: View {
    let result: PourResult
    let pourAgain: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            VStack(spacing: 6) {
                Text(result.title)
                    .font(.title2.weight(.semibold))
                    .fontDesign(.serif)
                    .multilineTextAlignment(.center)

                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(result.score, format: .number)
                        .font(.system(.largeTitle, design: .rounded).weight(.bold))
                        .monospacedDigit()
                    Text(result.band.title)
                        .font(.headline)
                        .foregroundStyle(.secondary)
                }

                Text(result.tip.text)
                    .font(.body)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilitySummary)

            Button(action: pourAgain) {
                Text("Pour again")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .tint(Color(red: 0.42, green: 0.25, blue: 0.14))
        }
        .padding(20)
        .frame(maxWidth: 420)
        .background(.regularMaterial, in: .rect(cornerRadius: 24))
        .padding(.horizontal, 16)
    }

    private var accessibilitySummary: String {
        "\(result.title). Score \(result.score), \(result.band.title). Tip: \(result.tip.text)"
    }
}

#Preview("Recognised") {
    ZStack {
        Color.brown.ignoresSafeArea()
        PourResultOverlay(
            result: PourResult(
                pattern: .heart, closest: .heart, confidence: 0.92, score: 82,
                breakdown: ScoreBreakdown(shape: 0.8, symmetry: 0.9, centering: 0.7, size: 1, definition: 1),
                tip: PourTip(.aimLeft)
            ),
            pourAgain: {}
        )
    }
}

#Preview("Unrecognised") {
    ZStack {
        Color.brown.ignoresSafeArea()
        PourResultOverlay(
            result: PourResult(
                pattern: nil, closest: .monksHead, confidence: 0.3, score: 41,
                breakdown: ScoreBreakdown(shape: 0, symmetry: 1, centering: 1, size: 0.4, definition: 0),
                tip: PourTip(.floatSooner)
            ),
            pourAgain: {}
        )
    }
}
