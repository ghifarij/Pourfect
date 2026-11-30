//
//  RemindersPausedNote.swift
//  Pourfect
//
//  Shown on Home after reminders paused themselves (DECISIONS "Daily habit"): a plain note
//  and one button to turn them back on. No guilt.
//

import SwiftUI

struct RemindersPausedNote: View {
    let turnOn: () -> Void

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                message
                Spacer(minLength: 0)
                button
            }
            VStack(alignment: .leading, spacing: 12) {
                message
                button
            }
        }
        .padding()
        .frame(maxWidth: 520)
        .background(Brand.surface, in: .rect(cornerRadius: 16))
    }

    private var message: some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text("Reminders are paused")
                    .font(.subheadline.weight(.semibold))
                Text("Turn them back on whenever you like.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        } icon: {
            Image(systemName: "bell.slash")
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    private var button: some View {
        Button("Turn On", action: turnOn)
            .buttonStyle(.bordered)
            .accessibilityHint("Turns daily reminders back on.")
    }
}

#Preview {
    RemindersPausedNote(turnOn: {})
        .padding()
        .background(Brand.background)
}
