//
//  GalleryView.swift
//  Pourfect
//
//  Placeholder: the gallery is built next (locked silhouettes, progress rings, best pours,
//  Practice drills). Start a drill with `AppRouter.startDrill(_:)`.
//

import SwiftUI

struct GalleryView: View {
    var body: some View {
        ContentUnavailableView("Gallery", systemImage: "square.grid.2x2",
                               description: Text("Your mastered patterns will live here."))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Brand.background)
            .navigationTitle("Gallery")
    }
}

#Preview {
    NavigationStack {
        GalleryView()
    }
}
