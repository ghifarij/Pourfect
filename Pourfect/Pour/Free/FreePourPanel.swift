//
//  FreePourPanel.swift
//  Pourfect
//
//  What the free Home pour says under the cup (DECISIONS "Free Home pour, Gallery tutorials,
//  9 patterns"): during the base fill, only how full the cup is (a one-word label and the
//  gauge; no band, no target, no instructions: those are the tutorial's), then only a short
//  "Level and draw" cue. Nothing names a pattern.
//

import SwiftUI

struct FreePourPanel: View {
    let session: FreePourSession
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let hud = session.hud
        Group {
            if hud.isFilling {
                fillGauge
                    .transition(.opacity)
            } else if hud.ending == nil {
                drawCue
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96)))
            }
        }
        .animation(reduceMotion ? .easeOut(duration: 0.2) : .smooth(duration: 0.3), value: hud)
    }

    /// "Fill" and the gauge in a floating capsule, the same chrome as the draw cue after it.
    private var fillGauge: some View {
        HStack(spacing: 12) {
            Text("Fill")
                .font(.headline)
                .foregroundStyle(Brand.espresso)
            CupFillGauge(session: session)
                .frame(width: 180)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .brandFloatingCapsule()
        // One element: "Cup fill, 31 percent".
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Cup fill")
        .accessibilityValue("\(Int((session.engine.fill * 100).rounded())) percent")
    }

    private var drawCue: some View {
        Label("Level and draw", systemImage: "drop.fill")
            .font(.headline)
            .foregroundStyle(Brand.espresso)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .brandFloatingCapsule()
            .accessibilityLabel("Level the cup and draw")
    }
}

/// How full the cup is, from the espresso to the brim. No band: the free pour has no target.
/// Read out by the panel around it.
private struct CupFillGauge: View {
    let session: FreePourSession

    var body: some View {
        let fill = session.engine.fill
        let empty = PourChoreography.espressoFill
        let share = CGFloat(min(max((fill - empty) / (1 - empty), 0), 1))
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(.quaternary)
                Capsule()
                    .fill(.tint)
                    .frame(width: max(share * proxy.size.width, 10))
            }
        }
        .frame(height: 10)
    }
}
