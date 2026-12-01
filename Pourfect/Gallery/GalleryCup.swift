//
//  GalleryCup.swift
//  Pourfect
//
//  The brand's cup on its saucer with something laid into the liquid: a pattern's dark
//  silhouette, your best pour, or the pattern in milk. An optional
//  crema ring around the saucer shows mastery progress. Decorative; the tile or card around
//  it carries the spoken description.
//

import SwiftUI
import UIKit

struct GalleryCup<Liquid: View>: View {
    /// 0…1 around the saucer, or nil for no ring.
    var ringFraction: Double?
    @ViewBuilder var liquid: Liquid

    /// The liquid's diameter as a share of the cup view's side (`EspressoCupView`'s inner wall).
    static var liquidShare: CGFloat { 0.54 }

    var body: some View {
        EspressoCupView()
            .overlay {
                GeometryReader { proxy in
                    let side = min(proxy.size.width, proxy.size.height)
                    let diameter = side * Self.liquidShare
                    liquid
                        .frame(width: diameter, height: diameter)
                        .clipShape(.circle)
                        .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
                }
            }
            .overlay {
                if let ringFraction {
                    GeometryReader { proxy in
                        let side = min(proxy.size.width, proxy.size.height)
                        ProgressRing(fraction: ringFraction, lineWidth: max(side * 0.022, 2.5))
                            .frame(width: side * 0.99, height: side * 0.99)
                            .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
                    }
                    .transition(.opacity)
                }
            }
            .aspectRatio(1, contentMode: .fit)
            .accessibilityHidden(true)
    }
}

/// What can be laid into the gallery cup's liquid.
enum GalleryLiquid {
    /// The silhouette of a pattern not yet mastered: darker than the crema, like its shadow.
    static let silhouetteInk = Color(red: 0.16, green: 0.08, blue: 0.04).opacity(0.78)
    /// Steamed milk: the "how to pour it" picture, and a mastered pattern without a stored
    /// picture.
    static let milk = Color(red: 0.98, green: 0.96, blue: 0.92)

    /// A white mask image tinted `color`.
    static func shape(_ image: CGImage?, color: Color) -> some View {
        ZStack {
            if let image {
                Image(decorative: image, scale: 1)
                    .resizable()
                    .renderingMode(.template)
                    .foregroundStyle(color)
            }
        }
    }

    /// A stored pour picture: square, with the liquid filling `PourSimulation.cupImageRadiusShare`
    /// of it, scaled so its liquid fills the cup's.
    static func pour(_ image: UIImage) -> some View {
        GeometryReader { proxy in
            let side = proxy.size.width / PourSimulation.cupImageRadiusShare
            Image(uiImage: image)
                .resizable()
                .interpolation(.high)
                .frame(width: side, height: side)
                .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
    }
}

#Preview {
    HStack {
        GalleryCup(ringFraction: 0.4) {
            GalleryLiquid.shape(PatternSilhouette.image(for: .heart, side: 256), color: GalleryLiquid.silhouetteInk)
        }
        GalleryCup {
            GalleryLiquid.shape(PatternSilhouette.image(for: .rosetta, side: 256), color: GalleryLiquid.milk)
        }
    }
    .padding()
    .background(Brand.background)
}

#Preview("Every pattern") {
    ScrollView {
        Grid(horizontalSpacing: 8, verticalSpacing: 8) {
            ForEach(Pattern.allCases) { pattern in
                GridRow {
                    Text(pattern.displayName)
                        .font(.caption)
                        .frame(width: 70, alignment: .leading)
                    GalleryCup {
                        GalleryLiquid.shape(PatternSilhouette.image(for: pattern, side: 256), color: GalleryLiquid.silhouetteInk)
                    }
                    GalleryCup {
                        GalleryLiquid.shape(PatternSilhouette.image(for: pattern, side: 256), color: GalleryLiquid.milk)
                    }
                }
            }
        }
        .padding()
    }
    .background(Brand.background)
}
