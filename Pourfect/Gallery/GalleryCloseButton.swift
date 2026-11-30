//
//  GalleryCloseButton.swift
//  Pourfect
//
//  The gallery cards' close button: the system close button on iOS 26 and later, a plain
//  Done before that.
//

import SwiftUI

struct GalleryCloseButton: ToolbarContent {
    let action: () -> Void

    var body: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            if #available(iOS 26, *) {
                Button(role: .close, action: action)
            } else {
                Button("Done", action: action)
            }
        }
    }
}
