//
//  PourDebugTools.swift
//  Pourfect
//
//  DEBUG only: the stats readout (FPS, p95, GPU, thermal, the guided pour's state), the
//  haptic–gyro probe and a Set level button, for the author's device check. Shown with the
//  `-pourDebugTools YES` launch argument, or long-press the pour screen's Start over button.
//

#if DEBUG
import SwiftUI

struct PourDebugTools: View {
    let session: GuidedPourSession
    let stats: SimulationStats
    let haptics: PourHaptics
    @State private var probe = HapticGyroProbe()

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            readout
            probeStatus
            HStack {
                Button("Set level", systemImage: "level", action: session.motion.calibrateLevel)
                Button("Haptic–gyro probe", systemImage: "waveform.path.ecg", action: runProbe)
                    .disabled(probe.isRunning)
            }
            .buttonStyle(.bordered)
            .labelStyle(.iconOnly)
        }
    }

    private func runProbe() {
        Task { await probe.run(haptics: haptics) }
    }

    @ViewBuilder private var probeStatus: some View {
        switch probe.state {
        case .finished(let report):
            Button(report.summary, action: probe.dismiss)
                .font(.caption2)
                .buttonStyle(.plain)
                .padding(8)
                .background(.ultraThinMaterial, in: .rect(cornerRadius: 8))
        case .measuring(let message):
            Text(message).font(.caption)
        case .failed(let message):
            Button(message, action: probe.dismiss).font(.caption).buttonStyle(.plain)
        default:
            EmptyView()
        }
    }

    private var readout: some View {
        let engine = session.engine
        let tilt = session.motion.currentPose.tiltAngle * 180 / .pi
        return VStack(alignment: .leading, spacing: 2) {
            row("FPS", Float(stats.framesPerSecond), unit: "", digits: 0)
            row("p95", Float(stats.p95FrameMilliseconds), unit: "ms", digits: 1)
            if let sim = stats.simulationGPUMilliseconds {
                row("Sim GPU", Float(sim), unit: "ms", digits: 2)
            }
            row("Frame GPU", Float(stats.frameGPUMilliseconds), unit: "ms", digits: 2)
            Text("Thermal \(thermalLabel)").foregroundStyle(.secondary)
            Divider()
            row("Fill", engine.fill * 100, unit: "%", digits: 0)
            row("Tilt", tilt, unit: "°", digits: 0)
            row("Move", Float(engine.currentMoveIndex.map { $0 + 1 } ?? 0), unit: "", digits: 0)
            row("Progress", engine.moveProgress * 100, unit: "%", digits: 0)
            row("Off line", engine.stats.strayVolume, unit: "mL", digits: 1)
            row("Deviation", engine.stats.meanDeviation, unit: "", digits: 2)
        }
        .font(.caption2.monospacedDigit())
        .padding(8)
        .frame(width: 170, alignment: .leading)
        .background(.regularMaterial, in: .rect(cornerRadius: 10))
        .allowsHitTesting(false)
    }

    private var thermalLabel: String {
        switch stats.thermalState {
        case .nominal: "nominal"
        case .fair: "fair"
        case .serious: "serious"
        case .critical: "critical"
        @unknown default: "unknown"
        }
    }

    private func row(_ label: String, _ value: Float, unit: String, digits: Int) -> some View {
        HStack(spacing: 4) {
            Text(label).foregroundStyle(.secondary)
            Text(value, format: .number.precision(.fractionLength(digits)))
            Text(unit).foregroundStyle(.secondary)
        }
    }
}
#endif
