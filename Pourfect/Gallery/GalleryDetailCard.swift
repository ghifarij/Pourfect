//
//  GalleryDetailCard.swift
//  Pourfect
//
//  A mastered tile's card (DECISIONS "Gallery tap behavior"): your best pour at full size,
//  its name, the mastery date, best score and pour count, a big **Practice** button (a drill
//  of this pattern) and one **Share** button (the system sheet, which includes Save Image).
//

import SwiftUI
import UIKit

struct GalleryDetailCard: View {
    let pattern: Pattern
    /// Closes the card, then starts the drill once it's gone.
    let practice: () -> Void

    @Environment(PracticeStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var picture: UIImage?
    @State private var png: Data?
    @State private var milkShape: CGImage?
    @State private var hasLoaded = false

    var body: some View {
        let model = GalleryDetailModel(progress: store.progress(for: pattern))
        let text = GalleryText()
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    pictureView(model)
                    VStack(spacing: 4) {
                        Text(model.title)
                            .brandTitle(.largeTitle)
                            .foregroundStyle(Brand.espresso)
                            .multilineTextAlignment(.center)
                            .accessibilityAddTraits(.isHeader)
                        if let line = model.masteredLine(text) {
                            Text(line)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                    }
                    stats(model, text: text)
                    actions(model)
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 24)
                .frame(maxWidth: 520)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
            .background(Brand.background)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { GalleryCloseButton { dismiss() } }
        }
        .task(id: model.progress.bestPour?.id) { await load(model) }
    }

    // MARK: Picture

    @ViewBuilder private func pictureView(_ model: GalleryDetailModel) -> some View {
        if let picture {
            Image(uiImage: picture)
                .resizable()
                .scaledToFit()
                .clipShape(.rect(cornerRadius: 28))
                .frame(maxWidth: 420)
                .accessibilityLabel(model.pictureLabel)
                .accessibilityAddTraits(.isImage)
        } else if hasLoaded {
            // Older pours kept no picture: the shape in milk, said plainly.
            VStack(spacing: 8) {
                GalleryCup {
                    GalleryLiquid.shape(milkShape, color: GalleryLiquid.milk)
                }
                .frame(maxWidth: 320)
                Text("No picture was kept of this pour.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        } else {
            Color.clear
                .aspectRatio(1, contentMode: .fit)
                .frame(maxWidth: 420)
        }
    }

    // MARK: Stats

    private func stats(_ model: GalleryDetailModel, text: GalleryText) -> some View {
        let score = model.bestScore.map { stat(value: "\($0)", caption: "Best score",
                                                spoken: "Best score \($0), \(model.bestBand ?? "")") }
        let pours = stat(value: "\(model.progress.pourCount)", caption: model.progress.pourCount == 1 ? "Pour" : "Pours",
                         spoken: model.pourCountLine(text))
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 0) {
                score
                if score != nil { Divider().frame(maxHeight: 48) }
                pours
            }
            VStack(spacing: 12) {
                score
                pours
            }
        }
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity)
        .background(Brand.surface, in: .rect(cornerRadius: 20))
    }

    private func stat(value: String, caption: String, spoken: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(.title, design: .rounded).bold())
                .monospacedDigit()
            Text(caption)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        // Never wrap mid-caption: when side by side doesn't fit, the stats stack instead.
        .fixedSize(horizontal: true, vertical: false)
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }

    // MARK: Actions

    private func actions(_ model: GalleryDetailModel) -> some View {
        VStack(spacing: 12) {
            Button(action: practice) {
                Label("Practice", systemImage: "drop.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .accessibilityHint("Pours a \(model.title) drill with a faint guide.")

            if let png {
                ShareLink(item: PourPicture(png: png, name: model.title),
                          preview: SharePreview(model.title, image: Image(uiImage: picture ?? UIImage()))) {
                    Label("Share", systemImage: "square.and.arrow.up")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
        }
        .controlSize(.large)
    }

    // MARK: Loading

    private func load(_ model: GalleryDetailModel) async {
        if let id = model.progress.bestPour?.id, let data = store.entry(id: id)?.image,
           let image = await UIImage(data: data)?.byPreparingForDisplay() {
            png = data
            picture = image
        } else {
            png = nil
            picture = nil
            milkShape = await GalleryArtwork.shared.silhouette(pattern, size: .card)
        }
        hasLoaded = true
    }
}

#Preview {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            GalleryDetailCard(pattern: .heart, practice: {})
        }
        .environment(PracticeStore.preview(pours: 4, pattern: .heart, score: 91))
}
