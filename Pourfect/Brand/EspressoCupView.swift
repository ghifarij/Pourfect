//
//  EspressoCupView.swift
//  Pourfect
//
//  The brand's cup of espresso seen from above, on its saucer: Home's start button and the
//  live tilting cup in onboarding. Drawn, not simulated; the real liquid is the Metal pour.
//
//  `tilt` is the cup-frame gravity's x/y (the side the liquid pools toward, +y = top of the
//  screen). The crema slides toward the low side and uncovers the wall on the high side,
//  the way a level surface looks inside a tilted cup.
//

import SwiftUI
import simd

struct EspressoCupView: View {
    /// Cup-frame gravity x/y; zero = level.
    var tilt: SIMD2<Float> = .zero

    var body: some View {
        Canvas { context, size in
            let s = min(size.width, size.height)
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            Self.draw(in: &context, center: c, side: s, tilt: tilt)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }

    // Fixed colours: it's a physical cup, the same in light and dark mode.
    private static let ceramic = Color(red: 0.99, green: 0.98, blue: 0.96)
    private static let ceramicShade = Color(red: 0.87, green: 0.84, blue: 0.80)
    private static let wall = Color(red: 0.80, green: 0.74, blue: 0.68)
    private static let cremaLight = Color(red: 0.80, green: 0.55, blue: 0.30)
    private static let cremaMid = Color(red: 0.62, green: 0.37, blue: 0.18)
    private static let cremaDark = Color(red: 0.36, green: 0.19, blue: 0.09)

    private static func draw(in context: inout GraphicsContext, center c: CGPoint, side s: CGFloat, tilt: SIMD2<Float>) {
        func circle(_ r: CGFloat, at p: CGPoint = c) -> Path {
            Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r))
        }

        // Saucer.
        let saucer = circle(s * 0.45)
        context.drawLayer { layer in
            layer.addFilter(.shadow(color: .black.opacity(0.16), radius: s * 0.018, y: s * 0.01))
            layer.fill(saucer, with: .color(ceramic))
        }
        context.stroke(circle(s * 0.385), with: .color(ceramicShade.opacity(0.6)), lineWidth: max(s * 0.004, 0.5))

        // Handle, toward the right.
        let handle = Path(roundedRect: CGRect(x: c.x + s * 0.29, y: c.y - s * 0.04, width: s * 0.145, height: s * 0.08),
                          cornerRadius: s * 0.04)
        context.drawLayer { layer in
            layer.addFilter(.shadow(color: .black.opacity(0.15), radius: s * 0.012, y: s * 0.006))
            layer.fill(handle, with: .color(ceramic))
        }

        // Cup body and lip.
        context.drawLayer { layer in
            layer.addFilter(.shadow(color: .black.opacity(0.22), radius: s * 0.025, y: s * 0.012))
            layer.fill(circle(s * 0.32), with: .color(ceramic))
        }

        // Inner wall, then the crema surface, shifted toward the low side and clipped by the wall.
        let inner = s * 0.27
        let innerPath = circle(inner)
        context.fill(innerPath, with: .radialGradient(Gradient(colors: [wall, ceramicShade]),
                                                       center: c, startRadius: 0, endRadius: inner))
        // Screen y grows downward; cup +y is the top of the screen.
        let lean = CGVector(dx: CGFloat(tilt.x), dy: CGFloat(-tilt.y))
        let shift = CGPoint(x: c.x + lean.dx * s * 0.11, y: c.y + lean.dy * s * 0.11)
        context.drawLayer { layer in
            layer.clip(to: innerPath)
            layer.fill(circle(inner * 1.02, at: shift), with: .radialGradient(
                Gradient(stops: [
                    .init(color: cremaLight, location: 0),
                    .init(color: cremaMid, location: 0.62),
                    .init(color: cremaDark, location: 1),
                ]),
                center: CGPoint(x: shift.x - inner * 0.15, y: shift.y - inner * 0.18),
                startRadius: 0, endRadius: inner * 1.1
            ))
            // A soft window highlight on the surface.
            let glint = CGRect(x: shift.x - inner * 0.55, y: shift.y - inner * 0.62, width: inner * 0.5, height: inner * 0.28)
            layer.fill(Path(ellipseIn: glint), with: .color(.white.opacity(0.16)))
        }
        // Rim shading where the lip meets the liquid.
        context.stroke(innerPath, with: .color(ceramicShade), lineWidth: max(s * 0.008, 1))
    }
}

#Preview("Level") {
    EspressoCupView().frame(width: 280).padding()
}

#Preview("Tilted toward you") {
    EspressoCupView(tilt: SIMD2(0.1, -0.4)).frame(width: 280).padding()
}
