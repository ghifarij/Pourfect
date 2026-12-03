//
//  FreePourPanel.swift
//  Pourfect
//
//  What the free Home pour says under the cup (DECISIONS "Free Home pour, Gallery tutorials,
//  9 patterns"): during the base fill, how full the cup is (no band, no target), then only
//  a short "Level and draw" cue. Nothing names a pattern.
//

import SwiftUI

struct FreePourPanel: View {
    let session: FreePourSession
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let hud = session.hud
        Group {
            if hud.isFilling {
                fillCard(canStop: hud.canStopFill)
                    .transition(.opacity)
            } else if hud.ending == nil {
                drawCue
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96)))
            }
        }
        .animation(reduceMotion ? .easeOut(duration: 0.2) : .smooth(duration: 0.3), value: hud)
    }

    private func fillCard(canStop: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Step 1 · Fill")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
            Text("Pour high")
                .font(.title3.bold())
                .foregroundStyle(Brand.espresso)
            Text(canStop
                 ? "Lift whenever you're ready to draw."
                 : "Tilt the cup toward you and hold a finger on it. The milk dives under the crema as the cup fills.")
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
            CupFillGauge(session: session)
                .padding(.top, 2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .brandCard(Brand.Radius.large)
        .shadow(color: .black.opacity(0.12), radius: 12, y: 4)
        .frame(maxWidth: 440)
        .padding(.horizontal, 16)
        .accessibilityElement(children: .combine)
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
        .accessibilityElement()
        .accessibilityLabel("Cup fill")
        .accessibilityValue("\(Int((fill * 100).rounded())) percent")
    }
}
