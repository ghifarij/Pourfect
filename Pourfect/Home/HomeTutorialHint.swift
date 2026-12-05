//
//  HomeTutorialHint.swift
//  Pourfect
//
//  Home's first-time hint (DECISIONS "Free Home pour, Gallery tutorials, 9 patterns"): one
//  quiet line under the cup, "New here? Learn monk's head first", that opens the monk's head
//  tutorial. It goes away for good once any tutorial has been poured to its last move. That
//  is read from the stored pours, so there is no flag to keep in step.
//

import SwiftUI

/// When Home shows the hint, and what it opens.
nonisolated enum TutorialHint {
    /// The first pattern on the ladder.
    static let pattern: Pattern = .monksHead

    static let text = "New here? Learn monk's head first"

    /// Shown until a tutorial (any pattern) has been finished. An unfinished tutorial, whose
    /// cup filled before the last move, doesn't hide it.
    static func isShown(for pours: [PourRecord]) -> Bool {
        pours.contains(where: \.isFinishedTutorial) == false
    }
}

struct HomeTutorialHint: View {
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            Text("New here? \(Text("Learn monk's head first").foregroundStyle(.tint))")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(minHeight: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(TutorialHint.text)
        .accessibilityHint("Opens the monk's head tutorial.")
    }
}

#Preview {
    HomeTutorialHint(open: {})
        .padding()
        .background(Brand.background)
}
