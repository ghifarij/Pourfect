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

    /// The few motion values the app uses, so screens move alike.
    enum Motion {
        static let cardEntrance = Animation.smooth(duration: 0.45)
        static let progress = Animation.smooth(duration: 0.8)
    }
}

extension View {
    /// The serif brand title: only for the app name and pattern titles.
    func brandTitle(_ style: Font = .title2) -> some View {
        font(style.bold()).fontDesign(.serif)
    }
}
