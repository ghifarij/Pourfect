//
//  MasteryMoment.swift
//  Pourfect
//
//  The short moment on the pour that masters a pattern: a crema seal settles in while its
//  ring draws closed, with one success haptic. Under Reduce Motion it simply fades in.
//  Once, quietly, then it stays as a plain row.
//

import SwiftUI

struct MasteryMoment: View {
    /// "Heart mastered".
    let line: String
    /// "Heart 3 / 3 · Mastered".
    let progressLine: String?
    var hapticsEnabled = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasAppeared = false
    /// The seal grows with its symbol at large text sizes.
    @ScaledMetric(relativeTo: .title) private var sealSide: CGFloat = 52

    var body: some View {
        HStack(spacing: 14) {
            seal
            VStack(alignment: .leading, spacing: 2) {
                Text(line)
                    .font(.headline)
                if let progressLine {
                    Text(progressLine)
                        .font(.subheadline)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
            .opacity(hasAppeared ? 1 : 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .sensoryFeedback(.success, trigger: hasAppeared) { _, appeared in hapticsEnabled && appeared }
        .onAppear(perform: appear)
    }

    private var sealBase: some View {
        ZStack {
            Circle()
                .fill(Brand.crema.opacity(0.16))
            Image(systemName: "checkmark.seal.fill")
                .font(.title)
                .foregroundStyle(Brand.crema)
        }
        .frame(width: sealSide, height: sealSide)
    }

    @ViewBuilder private var seal: some View {
        if reduceMotion {
            // A plain fade: no scaling, no drawing.
            sealBase
                .overlay { SealRing(trim: 1) }
                .opacity(hasAppeared ? 1 : 0)
                .accessibilityHidden(true)
        } else {
            sealBase
                .keyframeAnimator(initialValue: SealPose(), trigger: hasAppeared) { content, pose in
                    content
                        .overlay { SealRing(trim: pose.ring) }
                        .scaleEffect(pose.scale)
                        .opacity(pose.opacity)
                } keyframes: { _ in
                    KeyframeTrack(\.opacity) {
                        LinearKeyframe(0, duration: 0.2)
                        LinearKeyframe(1, duration: 0.2)
                    }
                    KeyframeTrack(\.scale) {
                        LinearKeyframe(0.5, duration: 0.2)
                        SpringKeyframe(1.12, duration: 0.35, spring: .bouncy)
                        SpringKeyframe(1, duration: 0.35, spring: .smooth)
                    }
                    KeyframeTrack(\.ring) {
                        LinearKeyframe(0, duration: 0.35)
                        CubicKeyframe(1, duration: 0.6)
                    }
                }
                .accessibilityHidden(true)
        }
    }

    private func appear() {
        withAnimation(.easeOut(duration: 0.3).delay(reduceMotion ? 0 : 0.35)) {
            hasAppeared = true
        }
    }
}

/// The crema ring that draws closed around the seal.
private nonisolated struct SealRing: View {
    var trim: Double

    var body: some View {
        Circle()
            .trim(from: 0, to: trim)
            .stroke(Brand.crema, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            .rotationEffect(.degrees(-90))
    }
}

/// The animated values of the seal, starting hidden.
private struct SealPose {
    var scale = 0.5
    var opacity = 0.0
    var ring = 0.0
}

#Preview {
    MasteryMoment(line: "Heart mastered", progressLine: "Heart 3 / 3 · Mastered")
        .padding()
}
