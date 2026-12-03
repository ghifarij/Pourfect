//
//  PourResultActions.swift
//  Pourfect
//
//  The result card's two buttons: **Pour again** (primary, the largest) and **Save to
//  Photos** beside it, compact so the card leaves the cup in view. A tutorial has **Again**
//  (primary) and **Done** instead; it saves nothing to Photos.
//

import SwiftUI

struct PourResultActions: View {
    let actions: ResultCardModel.Actions
    let photoState: PhotoSaveState
    let canSavePhoto: Bool
    let pourAgain: () -> Void
    let saveToPhotos: () -> Void
    let done: () -> Void

    @Environment(\.openURL) private var openURL

    var body: some View {
        switch actions {
        case .pourAgainAndSave: pourAgainAndSave
        case .againAndDone: againAndDone
        }
    }

    private var againAndDone: some View {
        HStack(spacing: 10) {
            Button(action: pourAgain) {
                Text("Again")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .brandProminentButton()
            .accessibilityHint("Empties the cup for another go at this tutorial.")

            // Narrower than Again, so the primary reads first.
            Button(action: done) {
                Text("Done")
                    .font(.headline)
                    .padding(.horizontal, 12)
            }
            .buttonStyle(.bordered)
            .accessibilityHint("Closes the tutorial.")
        }
        .controlSize(.large)
    }

    private var pourAgainAndSave: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                Button(action: pourAgain) {
                    Text("Pour again")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .brandProminentButton()

                Button(photoState.buttonTitle, systemImage: photoState.buttonSymbol, action: saveToPhotos)
                    .labelStyle(.iconOnly)
                    .font(.headline)
                    .buttonStyle(.bordered)
                    .disabled(canSavePhoto == false || photoState.allowsSaving == false)
                    .contentTransition(.symbolEffect(.replace))
                    .animation(.smooth, value: photoState)
            }
            .controlSize(.large)

            if let note = photoState.statusLine {
                Text(note)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .transition(.opacity)
            }
            if photoState == .notAllowed {
                Button("Open Settings", action: openSettings)
                    .font(.footnote.weight(.semibold))
                    .frame(minHeight: 44)
            }
        }
        .animation(.smooth, value: photoState)
    }

    private func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
    }
}
