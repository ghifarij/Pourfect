//
//  GalleryHowToCard.swift
//  Pourfect
//
//  A locked or started tile's card (DECISIONS "Gallery tap behavior"): the pattern poured in
//  milk on the crema, so a beginner sees what they're aiming for, and the moves in order. No target pour and no Practice button: patterns
//  unlock only through free pours on Home.
//

import SwiftUI

struct GalleryHowToCard: View {
    let pattern: Pattern

    @Environment(PracticeStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var art: CGImage?
    /// The step number's circle grows with the text.
    @ScaledMetric(relativeTo: .subheadline) private var badgeSide: CGFloat = 28

    var body: some View {
        let model = GalleryHowToModel(progress: store.progress(for: pattern))
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    GalleryCup {
                        GalleryLiquid.shape(art, color: GalleryLiquid.milk)
                    }
                    .frame(maxWidth: 260)

                    VStack(spacing: 4) {
                        Text(model.title)
                            .brandTitle(.largeTitle)
                            .foregroundStyle(Brand.espresso)
                            .multilineTextAlignment(.center)
                            .accessibilityAddTraits(.isHeader)
                        Text(model.tierLine)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                        if let progressLine = model.progressLine {
                            Text(progressLine)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                    }

                    steps(model)

                    Text(GalleryHowToModel.unlockNote)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
                .frame(maxWidth: 520)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
            .background(Brand.background)
            .navigationTitle("How to pour it")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { GalleryCloseButton { dismiss() } }
        }
        .task(id: pattern) { art = await GalleryArtwork.shared.silhouette(pattern, size: .card) }
    }

    private func steps(_ model: GalleryHowToModel) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(Array(model.steps.enumerated()), id: \.offset) { index, step in
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(index + 1, format: .number)
                        .font(.subheadline.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(Brand.espresso)
                        .frame(minWidth: badgeSide, minHeight: badgeSide)
                        .background(Brand.crema.opacity(0.22), in: .circle)
                    Text(step)
                        .font(.body)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Step \(index + 1): \(step)")
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .brandCard()
    }
}

#Preview {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            GalleryHowToCard(pattern: .simpleTulip)
        }
        .environment(PracticeStore.preview(pours: 2, pattern: .simpleTulip))
}

#Preview("Card only") {
    GalleryHowToCard(pattern: .threeLayerTulip)
        .environment(PracticeStore.preview(pours: 0, pattern: .threeLayerTulip))
}
