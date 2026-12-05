//
//  GalleryTileView.swift
//  Pourfect
//
//  One gallery tile: the cup (silhouette, progress ring, or your best pour), the pattern's
//  serif name and one quiet caption. Tapping opens its tutorial (or a mastered tile's detail
//  card); long-pressing a mastered tile offers Tutorial / Save to Photos / Share.
//
//  The reveal: a mastered pattern whose reveal hasn't played still shows its silhouette with
//  the ring one pour short. When the tile appears (its picture loaded), the ring closes, then
//  the silhouette gives way to your pour and the caption to the mastery date, and the
//  pattern is marked revealed so it never plays again. Under Reduce Motion it is a plain
//  crossfade. No sound, no haptic, no confetti.
//

import SwiftUI

struct GalleryTileView: View {
    let tile: GalleryTile
    let isRevealed: Bool
    let text: GalleryText
    /// Tap: the detail card (mastered) or the tutorial.
    let open: () -> Void
    /// Marks the reveal played. Called inside the reveal's animation.
    let markRevealed: () -> Void
    /// The long-press menu's Tutorial.
    let tutorial: () -> Void
    let saveToPhotos: (Data) -> Void

    @Environment(PracticeStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var silhouette: CGImage?
    @State private var art: BestPourArt?
    @State private var hasLoaded = false
    @State private var ringClosed = false

    var body: some View {
        let face = tile.face(isRevealed: isRevealed)
        Button(action: open) {
            VStack(spacing: 8) {
                cup(face)
                    // A single wide column (large text, wide windows) keeps the cup tile-sized.
                    .frame(maxWidth: 220)
                VStack(spacing: 2) {
                    Text(tile.name)
                        .brandTitle(.headline)
                        .foregroundStyle(Brand.espresso)
                        .multilineTextAlignment(.center)
                    // One spot, so the reveal crossfades the caption in place.
                    ZStack { caption(face) }
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
            }
            .padding(12)
            .frame(maxHeight: .infinity, alignment: .top)
            .brandCard()
            .contentShape(.rect(cornerRadius: Brand.Radius.card))
            .contentShape(.contextMenuPreview, .rect(cornerRadius: Brand.Radius.card))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tile.accessibilityLabel(text))
        .accessibilityHint(tile.isMastered ? "Shows your best pour." : "Opens its step-by-step tutorial.")
        .contextMenu {
            if tile.isMastered {
                Button("Tutorial", systemImage: "graduationcap", action: tutorial)
                if let art {
                    Button("Save to Photos", systemImage: "square.and.arrow.down") { saveToPhotos(art.png) }
                    ShareLink(item: PourPicture(png: art.png, name: tile.name),
                              preview: SharePreview(tile.name, image: Image(uiImage: art.thumbnail)))
                }
            }
        }
        .task(id: tile) { await load() }
    }

    // MARK: Cup

    private func cup(_ face: GalleryTileFace) -> some View {
        GalleryCup(ringFraction: ringFraction(face)) {
            ZStack {
                switch face {
                case .silhouette:
                    GalleryLiquid.shape(silhouette, color: GalleryLiquid.silhouetteInk)
                        .transition(.opacity)
                case .bestPour:
                    Group {
                        if let art {
                            GalleryLiquid.pour(art.thumbnail)
                        } else if hasLoaded {
                            GalleryLiquid.shape(silhouette, color: GalleryLiquid.milk)
                        }
                    }
                    .transition(reduceMotion ? AnyTransition.opacity : AnyTransition(.blurReplace))
                }
            }
        }
    }

    private func ringFraction(_ face: GalleryTileFace) -> Double? {
        guard case let .silhouette(fraction) = face, let fraction else { return nil }
        return ringClosed ? 1 : fraction
    }

    // MARK: Caption

    @ViewBuilder private func caption(_ face: GalleryTileFace) -> some View {
        switch (tile.state, face) {
        case (.locked, _):
            Text("Locked")
        case (.started, _):
            Text(tile.progressText ?? "")
                .monospacedDigit()
        case (.mastered, .silhouette):
            Text("\(tile.pattern.masteryThreshold) / \(tile.pattern.masteryThreshold)")
                .monospacedDigit()
                .transition(.opacity)
        case let (.mastered(date, _, _), .bestPour):
            Label {
                Text(text.shortDate(date))
            } icon: {
                Image(systemName: "checkmark.seal.fill")
                    .foregroundStyle(Brand.crema)
            }
            .labelStyle(GalleryCaptionLabelStyle())
            .transition(.opacity)
        }
    }

    // MARK: Loading and the reveal

    private func load() async {
        silhouette = GalleryArtwork.shared.cachedSilhouette(tile.pattern, size: .tile)
        if let id = tile.bestPourID { art = GalleryArtwork.shared.cachedPour(id) }
        if silhouette == nil { silhouette = await GalleryArtwork.shared.silhouette(tile.pattern, size: .tile) }
        if art == nil, let id = tile.bestPourID {
            art = await GalleryArtwork.shared.bestPour(id, store: store)
        }
        hasLoaded = true
        guard tile.isMastered, isRevealed == false, Task.isCancelled == false else { return }
        playReveal()
    }

    private func playReveal() {
        if reduceMotion {
            withAnimation(.easeInOut(duration: 0.6).delay(0.3)) { markRevealed() }
            return
        }
        // Let the push settle, close the ring on the last pour, then swap in your pour.
        withAnimation(.smooth(duration: 0.55).delay(0.35)) {
            ringClosed = true
        } completion: {
            withAnimation(.smooth(duration: 0.9)) { markRevealed() }
        }
    }
}

/// Icon and text side by side, tight, centred.
private struct GalleryCaptionLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) {
            configuration.icon
            configuration.title
        }
    }
}
