//
//  PourResultActions.swift
//  Pourfect
//
//  The result card's two buttons: **Pour again** (primary, the largest) and **Save to
//  Photos** beside it, compact so the card leaves the cup in view.
//

import SwiftUI

struct PourResultActions: View {
    let photoState: PhotoSaveState
    let canSavePhoto: Bool
    let pourAgain: () -> Void
    let saveToPhotos: () -> Void

    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                Button(action: pourAgain) {
                    Text("Pour again")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)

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
