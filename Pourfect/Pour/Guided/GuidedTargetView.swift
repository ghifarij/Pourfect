//
//  GuidedTargetView.swift
//  Pourfect
//
//  Where the stream should be right now, over the cup: a ring that fills while a push is
//  held, or a dot that moves ahead along a wiggle or cut. The guide line itself is drawn on
//  the coffee by the renderer; this is the cursor on top of it. Never takes touches.
//

import SwiftUI

struct GuidedTargetView: View {
    let session: GuidedPourSession
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { timeline in
            Canvas { context, _ in
                let engine = session.engine
                guard let move = engine.currentMove, let target = engine.target else { return }
                let geometry = session.geometry
                let centre = geometry.viewPoint(fromCup: target)
                let seconds = timeline.date.timeIntervalSinceReferenceDate
                let pulse = reduceMotion ? 0 : CGFloat(0.5 + 0.5 * sin(seconds * 2 * .pi / 1.2))
                let milk = Color(red: 0.99, green: 0.97, blue: 0.93)
                // A dark edge under every mark, so it reads on white milk as well as on crema.
                let edge = Color(red: 0.23, green: 0.13, blue: 0.07).opacity(0.55)

                if move.isPush {
                    let radius = geometry.radius * 0.115
                    let ring = Path(ellipseIn: CGRect(x: centre.x - radius, y: centre.y - radius,
                                                      width: radius * 2, height: radius * 2))
                    context.stroke(ring, with: .color(edge.opacity(0.5)), lineWidth: 5)
                    context.stroke(ring, with: .color(milk.opacity(0.35)), lineWidth: 3)
                    // The push's progress, clockwise from the top.
                    var arc = Path()
                    arc.addArc(center: centre, radius: radius, startAngle: .degrees(-90),
                               endAngle: .degrees(-90 + 360 * Double(engine.moveProgress)), clockwise: false)
                    context.drawLayer { layer in
                        layer.addFilter(.shadow(color: .black.opacity(0.3), radius: 2, y: 1))
                        layer.stroke(arc, with: .color(edge), style: StrokeStyle(lineWidth: 6.5, lineCap: .round))
                        layer.stroke(arc, with: .color(milk), style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    }
                } else {
                    let radius = 7 + 3 * pulse
                    let dot = Path(ellipseIn: CGRect(x: centre.x - radius, y: centre.y - radius,
                                                     width: radius * 2, height: radius * 2))
                    context.drawLayer { layer in
                        layer.addFilter(.shadow(color: .black.opacity(0.35), radius: 2, y: 1))
                        layer.stroke(dot, with: .color(edge), lineWidth: 4.5)
                        layer.stroke(dot, with: .color(milk), lineWidth: 2.5)
                    }
                }

                // Before a move starts, a soft halo shows where to begin.
                if engine.moveStarted == false {
                    let halo = geometry.radius * (0.16 + 0.04 * pulse)
                    let ring = Path(ellipseIn: CGRect(x: centre.x - halo, y: centre.y - halo,
                                                      width: halo * 2, height: halo * 2))
                    context.stroke(ring, with: .color(milk.opacity(0.25 + 0.25 * (1 - pulse))), lineWidth: 1.5)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
