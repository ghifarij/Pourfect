//
//  StreakToolbarLabel.swift
//  Pourfect
//
//  The streak in Home's top-left corner: a warm cup and the number of days.
//

import SwiftUI

struct StreakToolbarLabel: View {
    let streak: StreakDisplay

    var body: some View {
        Label {
            Text(streak.toolbarValue)
                .monospacedDigit()
                .bold()
        } icon: {
            Image(systemName: "cup.and.heat.waves.fill")
                .foregroundStyle(Brand.crema)
        }
        .labelStyle(.titleAndIcon)
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(streak.accessibilityLabel)
    }
}
