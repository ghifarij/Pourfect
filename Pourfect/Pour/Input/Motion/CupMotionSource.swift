//
//  CupMotionSource.swift
//  Pourfect
//
//  How the cup is held. The phone *is* the cup: device tilt is cup tilt.
//

/// Supplies the cup's pose. Read once per fixed simulation step.
protocol CupMotionSource: AnyObject {
    /// The latest pose, with gravity relative to the calibrated "level" hold.
    var currentPose: CupPose { get }
    func start()
    func stop()
    /// Treat the way the phone is held right now as a level cup.
    func calibrateLevel()
    /// The level hold in use. Settable so a saved calibration can be restored; read it after
    /// `calibrateLevel()` to save one.
    var calibration: CupLevelCalibration { get set }
}

enum CupMotionSources {
    /// Core Motion on a device. In a DEBUG Simulator build, the on-screen tilt pad,
    /// because the Simulator has no motion sensors.
    static func makeDefault(calibration: CupLevelCalibration = .identity,
                            tuning: PourTuning = .standard) -> any CupMotionSource {
        #if DEBUG && targetEnvironment(simulator)
        let source: any CupMotionSource = DebugTiltSource(tuning: tuning)
        #else
        let source: any CupMotionSource = CoreMotionCupSource(tuning: tuning)
        #endif
        source.calibration = calibration
        return source
    }
}
