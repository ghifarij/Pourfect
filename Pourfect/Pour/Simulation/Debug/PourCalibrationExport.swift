//
//  PourCalibrationExport.swift
//  Pourfect
//
//  DEBUG only. Keeps the last ended pour as Documents/last-pour.pfoam (the test-fixture
//  format), so real pours can be pulled off a device or the Simulator to calibrate recognition.
//

#if DEBUG
import Foundation

enum PourCalibrationExport {
    static func saveLastPour(_ snapshot: FoamSnapshot) {
        guard let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
        let small = snapshot.width % ReferencePourExporter.fixtureResolution == 0
            ? snapshot.downsampled(by: snapshot.width / ReferencePourExporter.fixtureResolution) : snapshot
        try? small.encoded().write(to: documents.appending(path: "last-pour.pfoam"))
    }
}
#endif
