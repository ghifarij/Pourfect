//
//  HomeStreakSummary.swift
//  Pourfect
//
//  The streak under Home's cup: the run in plain words, today, rest days held, and the
//  longest run and total days practiced, quietly. No blame when a run restarts.
//

import SwiftUI

struct HomeStreakSummary: View {
    let streak: StreakDisplay

    var body: some View {
        VStack(spacing: 8) {
            Text(streak.headline)
                .font(.title3.weight(.semibold))
                .multilineTextAlignment(.center)

            if streak.todayText != nil || streak.restDaysText != nil {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 16) { details }
                    VStack(spacing: 6) { details }
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
            }

            if let history = streak.historyText {
                Text(history)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var details: some View {
        if let today = streak.todayText {
            Label(today, systemImage: "checkmark.circle.fill")
        }
        if let rest = streak.restDaysText {
            Label(rest, systemImage: "moon.zzz.fill")
        }
    }
}
