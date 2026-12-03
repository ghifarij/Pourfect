//
//  PourStreamView.swift
//  Pourfect
//
//  The milk stream seen from above: a small glossy column where it meets the surface.
//

import SwiftUI

/// What the stream visual needs: the latest step and where the cup is.
protocol PourStreamSource: AnyObject, Observable {
    var latestStep: PourStep { get }
    var geometry: CupGeometry { get }
}

extension PourSession: PourStreamSource {}

struct PourStreamView: View {
    let session: any PourStreamSource

    var body: some View {
        Canvas { context, _ in
            let step = session.latestStep
            guard step.jet.isPouring else { return }
            let geometry = session.geometry
            let center = geometry.viewPoint(fromCup: step.jet.impact)
            let radius = max(CGFloat(step.jet.streamRadius) * geometry.radius * 0.55, 2.5)
            let rect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
            context.drawLayer { layer in
                layer.addFilter(.shadow(color: .black.opacity(0.25), radius: 3, x: 1, y: 2))
                layer.fill(
                    Path(ellipseIn: rect),
                    with: .radialGradient(
                        Gradient(colors: [.white, Color(white: 0.93), Color(white: 0.85)]),
                        center: CGPoint(x: center.x - radius * 0.35, y: center.y - radius * 0.35),
                        startRadius: 0, endRadius: radius * 1.3
                    )
                )
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
