//
//  ProgressRing.swift
//  Pourfect
//
//  A thin crema ring for mastery progress (0…1). Shared by the result card and the gallery.
//  Decorative: callers give the surrounding view the spoken progress.
//

import SwiftUI

struct ProgressRing: View {
    /// 0…1.
    var fraction: Double
    var lineWidth: CGFloat = 4

    var body: some View {
        ZStack {
            Circle()
                .stroke(.quaternary, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: min(max(fraction, 0), 1))
                .stroke(Brand.crema, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .padding(lineWidth / 2)
        .accessibilityHidden(true)
    }
}

#Preview {
    HStack(spacing: 20) {
        ProgressRing(fraction: 0).frame(width: 32, height: 32)
        ProgressRing(fraction: 0.4).frame(width: 32, height: 32)
        ProgressRing(fraction: 1).frame(width: 32, height: 32)
    }
    .padding()
}
