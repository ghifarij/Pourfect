//
//  DrillGuideOverlay.swift
//  Pourfect
//
//  Lays the drill's faint guide outline over the cup's liquid surface. Never takes touches.
//

import SwiftUI

struct DrillGuideOverlay: View {
    let pattern: Pattern
    /// Where the cup sits, in this view's coordinates (the pour view's `CupGeometry`).
    let geometry: CupGeometry

    @State private var image: CGImage?
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        ZStack {
            if let image {
                Image(decorative: image, scale: 1)
                    .resizable()
                    .renderingMode(.template)
                    .foregroundStyle(.white.opacity(0.55))
                    .frame(width: geometry.radius * 2, height: geometry.radius * 2)
                    .position(geometry.center)
                    .transition(.opacity)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task(id: pattern) {
            image = nil
            let pattern = pattern
            // Sharp at the cup's on-screen size, capped so building it stays quick.
            let side = min(Int((geometry.radius * 2 * displayScale).rounded()), 768)
            let built = await Task.detached(priority: .userInitiated) {
                DrillGuide.image(for: pattern, side: max(side, 128))
            }.value
            withAnimation(.easeOut(duration: 0.3)) { image = built }
        }
    }
}
