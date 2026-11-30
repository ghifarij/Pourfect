//
//  GalleryTileTests.swift
//  PourfectTests
//
//  The gallery's pure pieces: tile state from progress, what the cup shows before and after
//  the reveal, section grouping, VoiceOver labels and the card wording.
//

import Foundation
import Testing
@testable import Pourfect

@MainActor
struct GalleryTileTests {
    private typealias F = PracticeFixtures
    private let text = GalleryText(calendar: F.newYork, locale: Locale(identifier: "en_GB"),
                                   now: F.date(2026, 11, 30, 18))

    private func progress(_ pattern: Pattern, _ pours: [PourRecord]) -> PatternProgress {
        MasteryRules.progress(for: pattern, from: pours)
    }

    // MARK: Tile state

    @Test func noPoursIsLocked() {
        let tile = GalleryTile(progress: .empty(.rosetta))
        #expect(tile.state == .locked)
        #expect(tile.isMastered == false)
        #expect(tile.progressText == nil)
        #expect(tile.face(isRevealed: false) == .silhouette(ringFraction: nil))
        #expect(tile.face(isRevealed: true) == .silhouette(ringFraction: nil))
    }

    @Test func goodPoursBelowTheThresholdAreStarted() {
        let pours = F.dailyPours(.rosetta, from: F.date(2026, 11, 20), count: 2)
        let tile = GalleryTile(progress: progress(.rosetta, pours))
        #expect(tile.state == .started(progress: 2, threshold: 5))
        #expect(tile.progressText == "2 / 5")
        #expect(tile.face(isRevealed: false) == .silhouette(ringFraction: 0.4))
    }

    @Test func aPourBelowGoodStillStartsThePatternAtZero() {
        let pours = [F.pour(.rosetta, score: 50, at: F.date(2026, 11, 20))]
        let tile = GalleryTile(progress: progress(.rosetta, pours))
        #expect(tile.state == .started(progress: 0, threshold: 5))
        #expect(tile.progressText == "0 / 5")
        #expect(tile.face(isRevealed: false) == .silhouette(ringFraction: 0))
    }

    @Test func reachingTheThresholdIsMasteredWithTheBestPour() {
        let pours = [
            F.pour(.heart, score: 82, at: F.date(2026, 11, 28)),
            F.pour(.heart, score: 96, at: F.date(2026, 11, 29)),
            F.pour(.heart, score: 88, at: F.date(2026, 11, 30)),
        ]
        let tile = GalleryTile(progress: progress(.heart, pours))
        #expect(tile.state == .mastered(on: F.date(2026, 11, 30), bestScore: 96, bestPourID: pours[1].id))
        #expect(tile.masteredAt == F.date(2026, 11, 30))
        #expect(tile.bestPourID == pours[1].id)
        #expect(tile.progressText == nil)
    }

    @Test func aMasteredTileShowsItsSilhouetteUntilRevealed() {
        let tile = GalleryTile(pattern: .heart, state: .mastered(on: F.date(2026, 11, 30), bestScore: 96, bestPourID: UUID()))
        #expect(tile.face(isRevealed: false) == .silhouette(ringFraction: 2.0 / 3))
        #expect(tile.face(isRevealed: true) == .bestPour)
    }

    @Test func thePreRevealRingIsOnePourShortForEveryTier() {
        #expect(GalleryTile.preRevealRing(.heart) == 2.0 / 3)
        #expect(GalleryTile.preRevealRing(.rosetta) == 4.0 / 5)
        #expect(GalleryTile.preRevealRing(.stackedHearts) == 6.0 / 7)
        #expect(GalleryTile.preRevealRing(.basicSwan) == 9.0 / 10)
    }

    // MARK: Sections

    @Test func sectionsFollowTheTiersInCatalogOrder() {
        let sections = GallerySection.sections(from: MasteryRules.progress(from: []))
        #expect(sections.map(\.tier) == [.one, .two, .three, .four])
        #expect(sections.map { $0.tiles.map(\.pattern) } == [
            [.monksHead, .heart, .rippleHeart],
            [.simpleTulip, .wingedHeart, .rosetta],
            [.threeLayerTulip, .fiveLayerTulip, .stackedHearts],
            [.basicSwan],
        ])
        #expect(sections.flatMap(\.tiles).allSatisfy { $0.state == .locked })
    }

    @Test func sectionHeadersSayTheTierAndItsRule() {
        let sections = GallerySection.sections(from: [])
        #expect(sections.map(\.title) == ["Tier 1 · Beginner", "Tier 2 · Easy", "Tier 3 · Intermediate", "Tier 4 · Advanced"])
        #expect(sections.map(\.rule) == ["3 good pours to master", "5 good pours to master",
                                         "7 good pours to master", "10 good pours to master"])
    }

    @Test func sectionsUseEachPatternsOwnProgressInAnyOrder() {
        let pours = F.dailyPours(.heart, from: F.date(2026, 11, 20), count: 3)
            + F.dailyPours(.wingedHeart, from: F.date(2026, 11, 20), count: 1)
        let sections = GallerySection.sections(from: MasteryRules.progress(from: pours).reversed())
        let tiles = Dictionary(uniqueKeysWithValues: sections.flatMap(\.tiles).map { ($0.pattern, $0) })
        #expect(tiles[.heart]?.isMastered == true)
        #expect(tiles[.wingedHeart]?.state == .started(progress: 1, threshold: 5))
        #expect(tiles[.monksHead]?.state == .locked)
        #expect(tiles.count == Pattern.allCases.count)
    }

    // MARK: VoiceOver

    @Test func spokenLabels() {
        let mastered = GalleryTile(pattern: .heart, state: .mastered(on: F.date(2026, 11, 30), bestScore: 96, bestPourID: UUID()))
        #expect(mastered.accessibilityLabel(text) == "Heart, mastered on 30 November, best score 96")

        let started = GalleryTile(pattern: .rosetta, state: .started(progress: 2, threshold: 5))
        #expect(started.accessibilityLabel(text) == "Rosetta, locked, 2 of 5 good pours")

        let locked = GalleryTile(pattern: .basicSwan, state: .locked)
        #expect(locked.accessibilityLabel(text) == "Basic swan, locked")
    }

    @Test func aMasteryInAnEarlierYearSaysTheYear() {
        let tile = GalleryTile(pattern: .monksHead, state: .mastered(on: F.date(2025, 12, 31), bestScore: nil, bestPourID: nil))
        #expect(tile.accessibilityLabel(text) == "Monk's head, mastered on 31 December 2025")
        #expect(text.shortDate(F.date(2025, 12, 31)) == "31 Dec 2025")
        #expect(text.shortDate(F.date(2026, 11, 30)) == "30 Nov")
    }

    @Test func datesUseTheGivenTimeZone() {
        // 23:30 in New York on 30 November is already 1 December in London.
        let late = F.date(2026, 11, 30, 23, 30)
        #expect(text.fullDate(late) == "30 November 2026")
        let london = GalleryText(calendar: F.calendar("Europe/London"), locale: Locale(identifier: "en_GB"), now: late)
        #expect(london.fullDate(late) == "1 December 2026")
    }

    // MARK: Cards

    @Test func theDetailCardsFacts() {
        let pours = [
            F.pour(.heart, score: 82, at: F.date(2026, 11, 28)),
            F.pour(.heart, score: 96, at: F.date(2026, 11, 29)),
            F.pour(.heart, score: 88, at: F.date(2026, 11, 30)),
            F.pour(.heart, score: 40, at: F.date(2026, 11, 30, 14)),
        ]
        let model = GalleryDetailModel(progress: progress(.heart, pours))
        #expect(model.title == "Heart")
        #expect(model.masteredLine(text) == "Mastered on 30 November 2026")
        #expect(model.bestScore == 96)
        #expect(model.bestBand == "Excellent")
        #expect(model.pourCountLine(text) == "4 pours")
        #expect(model.pictureLabel == "Your best Heart, score 96.")
    }

    @Test func pourCountsAreSingularForOne() {
        #expect(text.pourCount(1) == "1 pour")
        #expect(text.pourCount(0) == "0 pours")
        #expect(text.pourCount(12) == "12 pours")
    }

    @Test func theHowToCardListsTheMovesAndWhereThePatternStands() {
        let fresh = GalleryHowToModel(progress: .empty(.simpleTulip))
        #expect(fresh.steps == Pattern.simpleTulip.howToPour)
        #expect(fresh.steps.isEmpty == false)
        #expect(fresh.tierLine == "Tier 2 · 5 good pours to master")
        #expect(fresh.progressLine == nil)

        let started = GalleryHowToModel(progress: progress(.simpleTulip, F.dailyPours(.simpleTulip, from: F.date(2026, 11, 20), count: 2)))
        #expect(started.progressLine == "2 of 5 good pours so far")
        #expect(GalleryHowToModel.unlockNote.contains("70"))
    }
}
