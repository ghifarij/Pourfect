//
//  GalleryView.swift
//  Pourfect
//
//  The gallery (DECISIONS "Gallery = locked silhouettes, your own best pour revealed",
//  "Free Home pour, Gallery tutorials, 9 patterns"): every pattern from the start, grouped by
//  tier. Locked patterns are dark silhouettes in a cup, started ones add a ring and "2 / 5",
//  mastered ones show your own best pour. A newly mastered pattern reveals itself once.
//
//  Tap a locked or started tile to open its tutorial straight away; tap a mastered tile for
//  its detail card (Tutorial, Share). Long-press a mastered tile for Tutorial / Save to
//  Photos / Share.
//

import SwiftUI

struct GalleryView: View {
    @Environment(PracticeStore.self) private var store
    @Environment(AppRouter.self) private var router
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.openURL) private var openURL

    /// The mastered pattern whose detail card is up.
    @State private var detail: Pattern?
    /// A tutorial asked for from the detail card; started once the card is gone.
    @State private var tutorialAfterCard: Pattern?
    @State private var width: CGFloat = 0
    /// The last Save to Photos from a tile's menu, for its short note.
    @State private var photoSave: PhotoSaveState = .idle

    private let spacing: CGFloat = 16

    var body: some View {
        let sections = GallerySection.sections(from: store.progress)
        let text = GalleryText()
        ScrollView {
            LazyVGrid(columns: columns, alignment: .center, spacing: spacing) {
                ForEach(sections) { section in
                    Section {
                        ForEach(section.tiles) { tile in
                            tileView(tile, text: text)
                        }
                    } header: {
                        header(section)
                    }
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 24)
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .background(Brand.background)
        .navigationTitle("Gallery")
        .sheet(item: $detail, onDismiss: startTutorialAfterCard) { pattern in
            GalleryDetailCard(pattern: pattern) { tutorialFromCard(pattern) }
        }
        .overlay(alignment: .bottom) { photoNote }
        .sensoryFeedback(.success, trigger: photoSave) { _, new in
            new == .saved && store.settings.hapticsEnabled
        }
    }

    // MARK: Grid

    private var columns: [GridItem] {
        // Before the first measurement, two columns is the common iPhone case.
        let count = width > 0
            ? GalleryLayout.columns(in: width - 32, isAccessibilitySize: dynamicTypeSize.isAccessibilitySize,
                                    spacing: spacing)
            : (dynamicTypeSize.isAccessibilitySize ? 1 : 2)
        return Array(repeating: GridItem(.flexible(), spacing: spacing, alignment: .top), count: count)
    }

    private func header(_ section: GallerySection) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(section.title)
                .font(.headline)
                .foregroundStyle(Brand.espresso)
                .accessibilityAddTraits(.isHeader)
            Text(section.rule)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 16)
        .accessibilityElement(children: .combine)
    }

    private func tileView(_ tile: GalleryTile, text: GalleryText) -> some View {
        GalleryTileView(
            tile: tile,
            isRevealed: store.settings.revealedPatterns.contains(tile.pattern),
            text: text,
            open: { open(tile) },
            markRevealed: { store.settings.markRevealed(tile.pattern) },
            tutorial: { router.startTutorial(tile.pattern) },
            saveToPhotos: save
        )
    }

    // MARK: Tutorial

    /// A mastered tile shows its detail card; any other goes straight to the tutorial.
    private func open(_ tile: GalleryTile) {
        if tile.isMastered {
            detail = tile.pattern
        } else {
            router.startTutorial(tile.pattern)
        }
    }

    private func tutorialFromCard(_ pattern: Pattern) {
        tutorialAfterCard = pattern
        detail = nil
    }

    /// The pour cover can't present over a sheet, so the tutorial waits for the card to go.
    private func startTutorialAfterCard() {
        guard let pattern = tutorialAfterCard else { return }
        tutorialAfterCard = nil
        router.startTutorial(pattern)
    }

    // MARK: Save to Photos

    private func save(_ png: Data) {
        guard photoSave != .saving else { return }
        photoSave = .saving
        Task {
            let state = await CupPhotoSaver.save(png: png)
            withAnimation(.smooth) { photoSave = state }
            if let note = state.statusLine {
                AccessibilityNotification.Announcement(note).post()
            }
        }
    }

    @ViewBuilder private var photoNote: some View {
        if let note = photoSave.statusLine {
            HStack(spacing: 12) {
                Text(note)
                    .font(.subheadline)
                    .multilineTextAlignment(.leading)
                if photoSave == .notAllowed {
                    Button("Open Settings", action: openSettings)
                        .font(.subheadline.weight(.semibold))
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .brandFloatingCapsule()
            .padding()
            .transition(.opacity)
            .task(id: photoSave) {
                // A note, not a banner: it goes away on its own.
                try? await Task.sleep(for: .seconds(photoSave == .notAllowed ? 6 : 2.5))
                withAnimation(.smooth) { photoSave = .idle }
            }
        }
    }

    private func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
    }
}

#Preview("New") {
    NavigationStack {
        GalleryView()
    }
    .environment(PracticeStore.preview())
    .environment(AppRouter())
}

#Preview("Hearts mastered") {
    NavigationStack {
        GalleryView()
    }
    .environment(PracticeStore.preview(pours: 4, pattern: .heart, score: 91))
    .environment(AppRouter())
}
