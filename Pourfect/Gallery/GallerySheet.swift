//
//  GallerySheet.swift
//  Pourfect
//
//  The gallery card on screen: a mastered pattern's best pour, or how to pour one.
//

/// Which card is up.
enum GallerySheet: Identifiable, Hashable {
    case bestPour(Pattern)
    case howTo(Pattern)

    var id: Self { self }
}
