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
}

enum CupMotionSources {
    /// Core Motion on a device. In a DEBUG Simulator build, the on-screen tilt pad,
    /// because the Simulator has no motion sensors.
    static func makeDefault(tuning: PourTuning = .standard) -> any CupMotionSource {
        #if DEBUG && targetEnvironment(simulator)
        DebugTiltSource(tuning: tuning)
        #else
        CoreMotionCupSource(tuning: tuning)
        #endif
    }
}
