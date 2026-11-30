//
//  PourPicture.swift
//  Pourfect
//
//  A stored cup picture to hand to the share sheet as a PNG image, so the sheet offers Save
//  Image alongside the usual destinations.
//

import CoreTransferable
import Foundation
import UniformTypeIdentifiers

nonisolated struct PourPicture: Transferable, Sendable {
    let png: Data
    /// The pattern's name, used for the file name ("Heart.png").
    let name: String

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { picture in picture.png }
            .suggestedFileName { "\($0.name).png" }
    }
}
