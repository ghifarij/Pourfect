//
//  SettingsView.swift
//  Pourfect
//
//  Exactly the settings DECISIONS "Settings contents" lists: Reminder on/off and time,
//  Haptics, Sound, Cup hand, Recalibrate tilt. Nothing else.
//

import SwiftUI

struct SettingsView: View {
    @Environment(PracticeStore.self) private var store
    @Environment(\.calendar) private var calendar
    @Environment(\.openURL) private var openURL

    /// The switch as shown; it flips back if iOS refuses notifications.
    @State private var remindersOn: Bool
    @State private var reminderDate: Date
    @State private var notificationsRefused = false
    @State private var hold = LiveCupHold()
    @State private var levelConfirmations = 0

    init(settings: PracticeSettings) {
        _remindersOn = State(initialValue: settings.remindersEnabled)
        let time = settings.reminderTime
        _reminderDate = State(initialValue: Calendar.current.date(bySettingHour: time.hour, minute: time.minute,
                                                                  second: 0, of: .now) ?? .now)
    }

    var body: some View {
        @Bindable var settings = store.settings
        Form {
            Section {
                Toggle("Daily reminder", isOn: $remindersOn)
                if remindersOn {
                    DatePicker("Time", selection: $reminderDate, displayedComponents: .hourAndMinute)
                }
            } header: {
                Text("Reminder")
            } footer: {
                reminderFooter
            }
            .listRowBackground(Brand.surface)

            Section {
                Toggle("Haptics", isOn: $settings.hapticsEnabled)
                Toggle("Sound", isOn: $settings.soundEnabled)
            } header: {
                Text("Feedback")
            } footer: {
                Text("Pour sounds arrive in a later update. Your choice is kept for then.")
            }
            .listRowBackground(Brand.surface)

            Section {
                Picker("Cup hand", selection: $settings.cupHand) {
                    ForEach(CupHand.allCases) { hand in
                        Text(hand.title).tag(hand)
                    }
                }
                Button(action: recalibrate) {
                    HStack {
                        Label("Recalibrate tilt", systemImage: "level")
                        Spacer()
                        if levelConfirmations > 0 {
                            Text("Level set")
                                .foregroundStyle(.secondary)
                                .transition(.opacity)
                        }
                    }
                }
                .sensoryFeedback(.success, trigger: levelConfirmations) { _, _ in settings.hapticsEnabled }
            } header: {
                Text("Cup")
            } footer: {
                Text("Hold the phone the way you hold your cup, then tap Recalibrate tilt.")
            }
            .listRowBackground(Brand.surface)
        }
        // Switches take the brand accent rather than the system green.
        .tint(.accentColor)
        .scrollContentBackground(.hidden)
        .background(Brand.background)
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: remindersOn) { _, on in changeReminders(on) }
        .onChange(of: reminderDate) { _, date in changeReminderTime(date) }
        .onAppear(perform: hold.start)
        .onDisappear(perform: hold.stop)
        .animation(.smooth, value: remindersOn)
        .animation(.smooth, value: levelConfirmations)
    }

    @ViewBuilder private var reminderFooter: some View {
        if notificationsRefused {
            VStack(alignment: .leading, spacing: 6) {
                Text("Notifications for Pourfect are off. You can allow them in iOS Settings.")
                Button("Open Settings", action: openSystemSettings)
                    .font(.footnote.weight(.semibold))
            }
        } else {
            Text("One nudge, only on days you haven't poured yet.")
        }
    }

    // MARK: Actions

    private func changeReminders(_ on: Bool) {
        guard on != store.settings.remindersEnabled else { return }
        Task {
            let isOn = await store.setRemindersEnabled(on)
            notificationsRefused = on && isOn == false
            if isOn != remindersOn { remindersOn = isOn }
        }
    }

    private func changeReminderTime(_ date: Date) {
        let time = ReminderTime(date, calendar: calendar)
        guard time != store.settings.reminderTime else { return }
        Task { await store.setReminderTime(time) }
    }

    private func recalibrate() {
        Task {
            let calibration = await hold.setLevel()
            store.settings.cupLevelReference = calibration.reference
            levelConfirmations += 1
        }
    }

    private func openSystemSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
    }
}

#Preview {
    let store = PracticeStore.preview()
    NavigationStack {
        SettingsView(settings: store.settings)
    }
    .environment(store)
}
