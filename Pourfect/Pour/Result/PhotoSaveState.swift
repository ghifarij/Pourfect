//
//  PhotoSaveState.swift
//  Pourfect
//
//  Where the result card's **Save to Photos** stands. Nothing is ever saved automatically.
//

nonisolated enum PhotoSaveState: Sendable, Equatable {
    case idle
    case saving
    case saved
    /// Add-only access was refused; the card points to Settings.
    case notAllowed
    case failed

    /// The button's name (also what VoiceOver reads).
    var buttonTitle: String {
        switch self {
        case .idle, .failed, .notAllowed: "Save to Photos"
        case .saving: "Saving to Photos"
        case .saved: "Saved to Photos"
        }
    }

    var buttonSymbol: String {
        self == .saved ? "checkmark" : "square.and.arrow.down"
    }

    var allowsSaving: Bool {
        switch self {
        case .idle, .failed, .notAllowed: true
        case .saving, .saved: false
        }
    }

    /// A short line under the buttons, or nil.
    var statusLine: String? {
        switch self {
        case .idle, .saving: nil
        case .saved: "Saved to Photos."
        case .notAllowed: "Pourfect can't add photos yet. You can allow it in Settings."
        case .failed: "That didn't save. Try again."
        }
    }
}
