//
//  GuidedPourPanel.swift
//  Pourfect
//
//  What to do now, under the cup (DECISIONS "Guided two-stage pour"): the stage, the move's
//  name and one sentence, and the moves as dots. During the base fill it holds the fill gauge
//  with its target band; once the fill is in the band it says to stop.
//

import SwiftUI

struct GuidedPourPanel: View {
    let session: GuidedPourSession

    var body: some View {
        let hud = session.hud
        let moves = session.choreography.moves
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(stageLine(hud, count: moves.count))
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .textCase(.uppercase)
                Spacer()
                if hud.isFilling == false {
                    MoveDots(count: moves.count, current: hud.move ?? moves.count)
                }
            }
            Text(title(hud, moves: moves))
                .font(.title3.bold())
                .foregroundStyle(Brand.espresso)
            Text(instruction(hud, moves: moves))
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
            if hud.isFilling {
                FillGauge(session: session)
                    .padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .brandCard(Brand.Radius.large)
        .shadow(color: .black.opacity(0.12), radius: 12, y: 4)
        .frame(maxWidth: 440)
        .padding(.horizontal, 16)
        .accessibilityElement(children: .combine)
        .animation(.smooth(duration: 0.25), value: hud)
    }

    private func stageLine(_ hud: GuidedPourHUD, count: Int) -> String {
        if hud.isFilling { return "Step 1 · Fill" }
        if let move = hud.move { return "Step 2 · Draw · move \(move + 1) of \(count)" }
        return "Done"
    }

    private func title(_ hud: GuidedPourHUD, moves: [PourMove]) -> String {
        if hud.isFilling { return hud.fillInBand ? "Stop" : "Pour high" }
        guard let index = hud.move else { return "Done" }
        if hud.awaitingLift { return index == 0 ? "Stop" : "Lift" }
        return moves[index].title
    }

    private func instruction(_ hud: GuidedPourHUD, moves: [PourMove]) -> String {
        if hud.isFilling {
            return hud.fillInBand
                ? "Lift your finger now. The base is in; next comes the drawing."
                : "Tilt the cup toward you and hold a finger on it. The milk dives under the crema as the cup fills."
        }
        guard let index = hud.move else { return "" }
        if hud.awaitingLift {
            return index == 0
                ? "Lift your finger. Then level the cup and start on the guide."
                : "Lift your finger to stop pouring, then start the next move on its dot."
        }
        return moves[index].instruction
    }
}

/// One dot per move: done, current, to come.
private struct MoveDots: View {
    let count: Int
    let current: Int

    var body: some View {
        HStack(spacing: 5) {
            ForEach(0..<count, id: \.self) { index in
                Circle()
                    .fill(index < current ? AnyShapeStyle(.tint) : AnyShapeStyle(.quaternary))
                    .overlay {
                        if index == current {
                            Circle().strokeBorder(.tint, lineWidth: 1.5)
                        }
                    }
                    .frame(width: 8, height: 8)
            }
        }
        .accessibilityHidden(true)
    }
}

/// The cup's fill as a bar, with the band to stop in.
private struct FillGauge: View {
    let session: GuidedPourSession

    var body: some View {
        let engine = session.engine
        let band = session.choreography.fillBand
        let empty = PourChoreography.espressoFill
        // The bar runs from the espresso to the limit.
        let span = session.choreography.fillLimit - empty
        let share = { (value: Float) in CGFloat(min(max((value - empty) / span, 0), 1)) }
        GeometryReader { proxy in
            let width = proxy.size.width
            ZStack(alignment: .leading) {
                Capsule().fill(.quaternary)
                Rectangle()
                    .fill(Brand.crema.opacity(0.35))
                    .frame(width: (share(band.upperBound) - share(band.lowerBound)) * width)
                    .offset(x: share(band.lowerBound) * width)
                Capsule()
                    .fill(engine.isFillInBand ? AnyShapeStyle(Brand.crema) : AnyShapeStyle(.tint))
                    .frame(width: max(share(engine.fill) * width, 10))
            }
            .clipShape(.capsule)
        }
        .frame(height: 10)
        .accessibilityElement()
        .accessibilityLabel("Cup fill")
        .accessibilityValue("\(Int((engine.fill * 100).rounded())) percent")
    }
}
