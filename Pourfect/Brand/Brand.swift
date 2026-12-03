//
//  Brand.swift
//  Pourfect
//
//  The brand in one place (DECISIONS "Brand: Pourfect, warm café, restrained"): espresso
//  browns, crema gold, milk white, light and dark from the asset catalog. SF Pro with Dynamic
//  Type everywhere; the system serif only for the app name and pattern titles.
//

import SwiftUI

enum Brand {
    /// Screen background: warm milk paper in light mode, espresso night in dark mode.
    static let background = Color(.brandBackground)
    /// Cards and grouped content on top of `background`.
    static let surface = Color(.brandSurface)
    /// Crema gold. For rings, seals and icons, not for body text on light backgrounds.
    static let crema = Color(.crema)
    /// Warm ink for brand titles.
    static let espresso = Color(.espresso)
    /// Steamed-milk white.
    static let milk = Color(.milk)
    /// Text and symbols on an accent fill (prominent buttons): milk paper on espresso brown in
    /// light mode, espresso night on latte in dark mode. Both pairs are above 7:1.
    static let onAccent = Color(.brandBackground)

    /// Corner radii, so cards and tiles round alike.
    enum Radius {
        /// Cards and tiles laid on the screen background.
        static let card: CGFloat = 20
        /// Large floating cards and full-size pictures (the result card, a best pour).
        static let large: CGFloat = 28
    }

    /// The few motion values the app uses, so screens move alike.
    enum Motion {
        static let cardEntrance = Animation.smooth(duration: 0.45)
        static let progress = Animation.smooth(duration: 0.8)
    }
}

extension View {
    /// The screen's main action: a large prominent button in the accent colour, with its label
    /// in `Brand.onAccent` so it stays readable in both modes.
    func brandProminentButton() -> some View {
        buttonStyle(.borderedProminent)
            .controlSize(.large)
            .foregroundStyle(Brand.onAccent)
    }

    /// A surface card on the screen background, rounded like every other card.
    func brandCard(_ radius: CGFloat = Brand.Radius.card) -> some View {
        background(Brand.surface, in: .rect(cornerRadius: radius))
    }

    /// A floating capsule over content (the pour's title chip, a short note): Liquid Glass on iOS 26
    /// and later, like the buttons beside it; a material before that.
    @ViewBuilder func brandFloatingCapsule() -> some View {
        if #available(iOS 26, *) {
            glassEffect(.regular, in: .capsule)
        } else {
            background(.regularMaterial, in: .capsule)
        }
    }

    /// The serif brand title: only for the app name and pattern titles.
    func brandTitle(_ style: Font = .title2) -> some View {
        font(style.bold()).fontDesign(.serif)
    }
}
