//
//  HomePatternPicker.swift
//  Pourfect
//
//  Which pattern Home's cup pours (DECISIONS "Home pours the picked pattern, guided"). It
//  starts on the first pattern not yet mastered; a menu, grouped by tier, picks any other
//  (the ladder stays open). The menu's rows are toggles, so the system draws the checkmark
//  and every row lines up; each row says, under its name, how far that pattern has come.
//

import SwiftUI

struct HomePatternPicker: View {
    let pattern: Pattern
    /// Every pattern's progress, in any order.
    let progress: [PatternProgress]
    let choose: (Pattern) -> Void

    var body: some View {
        VStack(spacing: 4) {
            Menu {
                // Toggle rows, not a Picker: inside a Menu a Picker flattens its Sections and
                // drops each row's second Text. A Toggle row gets the system checkmark column
                // (so every row lines up) and shows its second Text as a subtitle.
                ForEach(PatternTier.withPatterns, id: \.self) { tier in
                    Section("Tier \(tier.rawValue) · \(tier.levelName)") {
                        ForEach(tier.patterns) { item in
                            Toggle(isOn: isChosen(item)) {
                                Text(item.displayName)
                                Text(Self.status(of: progress(for: item)))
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
                .frame(minHeight: 44)
                .contentShape(.rect)
            }
            .accessibilityLabel("Pattern: \(pattern.displayName)")
            .accessibilityValue(Self.status(of: progress(for: pattern)))
            .accessibilityHint("Choose which pattern to pour.")

            Text(Self.status(of: progress(for: pattern)))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
        }
    }

    /// "Mastered", or "2 of 3 good pours".
    static func status(of progress: PatternProgress) -> String {
        progress.isMastered ? "Mastered" : "\(progress.progress) of \(progress.threshold) good pours"
    }

    /// On for the chosen pattern; turning a row on picks it (turning the chosen one off does nothing).
    private func isChosen(_ item: Pattern) -> Binding<Bool> {
        Binding(get: { item == pattern }, set: { isOn in if isOn { choose(item) } })
    }

    private func progress(for pattern: Pattern) -> PatternProgress {
        progress.first { $0.pattern == pattern } ?? .empty(pattern)
    }
}

#Preview {
    @Previewable @State var pattern = Pattern.heart
    let store = PracticeStore.preview(pours: 9)
    HomePatternPicker(pattern: pattern, progress: store.progress) { pattern = $0 }
        .padding()
        .background(Brand.background)
}
