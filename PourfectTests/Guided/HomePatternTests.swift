//
//  HomePatternTests.swift
//  PourfectTests
//
//  The pattern Home pours: the user's pick, or the first one not yet mastered.
//

import Foundation
import Testing
@testable import Pourfect

@MainActor
struct HomePatternTests {
    private static func progress(mastered: Set<Pattern>) -> [PatternProgress] {
        Pattern.allCases.map { pattern in
            var p = PatternProgress.empty(pattern)
            if mastered.contains(pattern) { p.masteredAt = Date(timeIntervalSince1970: 0) }
            return p
        }
    }

    @Test func aNewUserStartsWithTheFirstPattern() {
        #expect(PracticeSettings.homePattern(chosen: nil, progress: Self.progress(mastered: [])) == .monksHead)
        #expect(PracticeSettings.homePattern(chosen: nil, progress: []) == .monksHead)
    }

    @Test func defaultsToTheFirstUnmasteredPatternInLadderOrder() {
        #expect(PracticeSettings.homePattern(chosen: nil, progress: Self.progress(mastered: [.monksHead])) == .heart)
        // A gap in the ladder is filled first.
        let gap = Self.progress(mastered: [.monksHead, .rippleHeart, .simpleTulip])
        #expect(PracticeSettings.homePattern(chosen: nil, progress: gap) == .heart)
    }

    @Test func onceEverythingIsMasteredItStaysOnTheLastPattern() {
        let all = Self.progress(mastered: Set(Pattern.allCases))
        #expect(PracticeSettings.homePattern(chosen: nil, progress: all) == Pattern.allCases.last)
    }

    @Test func aChosenPatternWins() {
        #expect(PracticeSettings.homePattern(chosen: .rosetta, progress: Self.progress(mastered: [])) == .rosetta)
        let all = Self.progress(mastered: Set(Pattern.allCases))
        #expect(PracticeSettings.homePattern(chosen: .heart, progress: all) == .heart)
    }

    @Test func theChosenPatternPersists() {
        let defaults = UserDefaults.fresh()
        let settings = PracticeSettings(defaults: defaults)
        #expect(settings.chosenHomePattern == nil)
        settings.chosenHomePattern = .stackedHearts
        #expect(PracticeSettings(defaults: defaults).chosenHomePattern == .stackedHearts)
        settings.chosenHomePattern = nil
        #expect(PracticeSettings(defaults: defaults).chosenHomePattern == nil)
    }
}
