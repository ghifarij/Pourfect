//
//  HomePatternPicker.swift
//  Pourfect
//
//  Which pattern Home's cup pours (DECISIONS "Guided two-stage pour"): every pour follows a
//  pattern's guide, so Home names it under the cup. It starts on the first pattern not yet
//  mastered; a menu, grouped by tier, picks any other (the ladder stays open).
//

import SwiftUI

struct HomePatternPicker: View {
    let pattern: Pattern
    let progress: PatternProgress
    let allProgress: [PatternProgress]
    let choose: (Pattern) -> Void

    var body: some View {
        VStack(spacing: 4) {
            Menu {
                ForEach(PatternTier.allCases, id: \.self) { tier in
                    Section("Tier \(tier.rawValue) · \(tier.levelName)") {
                        ForEach(Pattern.allCases.filter { $0.tier == tier }) { item in
                            Button {
                                choose(item)
                            } label: {
                                if item == pattern {
                                    Label(item.displayName, systemImage: "checkmark")
                                } else if isMastered(item) {
                                    Label(item.displayName, systemImage: "seal.fill")
                                } else {
                                    Text(item.displayName)
                                }
                            }
                        }
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    Text(pattern.displayName)
                        .brandTitle(.title2)
                        .foregroundStyle(Brand.espresso)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.tint)
                }
                .contentShape(.rect)
            }
            .accessibilityLabel("Pattern: \(pattern.displayName)")
            .accessibilityHint("Choose which pattern to pour.")

            Text(progressLine)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private var progressLine: String {
        progress.isMastered ? "Mastered" : "\(progress.progressText) good pours"
    }

    private func isMastered(_ pattern: Pattern) -> Bool {
        allProgress.first { $0.pattern == pattern }?.isMastered ?? false
    }
}
