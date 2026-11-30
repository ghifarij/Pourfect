//
//  ResultProgressRow.swift
//  Pourfect
//
//  "Heart 2 / 3" with a ring that fills from where it was before this pour.
//

import SwiftUI

struct ResultProgressRow: View {
    let line: String
    let from: Double
    let to: Double

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown: Double?

    var body: some View {
        HStack(spacing: 10) {
            ProgressRing(fraction: shown ?? from, lineWidth: 3.5)
                .frame(width: 24, height: 24)
            Text(line)
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
        .onAppear(perform: fill)
    }

    private func fill() {
        guard reduceMotion == false else {
            shown = to
            return
        }
        withAnimation(Brand.Motion.progress.delay(0.3)) { shown = to }
    }
}

#Preview {
    ResultProgressRow(line: "Heart 2 / 3", from: 1 / 3, to: 2 / 3)
        .padding()
}
