//
//  CupPhotoSaver.swift
//  Pourfect
//
//  Saves the finished cup to Photos with add-only access (no reading the library).
//

import Foundation
import Photos

nonisolated enum CupPhotoSaver {
    static func save(png: Data) async -> PhotoSaveState {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else { return .notAllowed }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetCreationRequest.forAsset().addResource(with: .photo, data: png, options: nil)
            }
            return .saved
        } catch {
            return .failed
        }
    }
}
