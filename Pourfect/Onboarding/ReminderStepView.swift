//
//  ReminderStepView.swift
//  Pourfect
//
//  Onboarding 2, the reminder: "Nudge me if I haven't poured by", a time (7:00 PM by
//  default), then **Turn On** (the iOS permission prompt) or **Not Now**.
//

import SwiftUI

struct ReminderStepView: View {
    let onFinish: () -> Void

    @Environment(PracticeStore.self) private var store
    @Environment(\.calendar) private var calendar
    @State private var time = Calendar.current.date(bySettingHour: ReminderTime.standard.hour,
                                                    minute: ReminderTime.standard.minute, second: 0, of: .now) ?? .now
    @State private var isAsking = false

    var body: some View {
        OnboardingPage {
            VStack(spacing: 8) {
                Image(systemName: "bell.fill")
                    .font(.largeTitle)
                    .foregroundStyle(Brand.crema)
                    .accessibilityHidden(true)
                Text("Reminder")
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                Text("Nudge me if I haven't poured by")
                    .font(.title3)
                    .multilineTextAlignment(.center)
            }

            DatePicker("Reminder time", selection: $time, displayedComponents: .hourAndMinute)
                .datePickerStyle(.wheel)
                .labelsHidden()

            Text("At most one a day, and only if you haven't poured yet. You can change it in Settings.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        } actions: {
            Button(action: turnOn) {
                Text("Turn On")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(isAsking)

            Button("Not Now", action: onFinish)
                .controlSize(.large)
                .frame(minHeight: 44)
                .disabled(isAsking)
        }
    }

    private func turnOn() {
        isAsking = true
        store.settings.reminderTime = ReminderTime(time, calendar: calendar)
        Task {
            await store.enableReminders()
            onFinish()
        }
    }
}
