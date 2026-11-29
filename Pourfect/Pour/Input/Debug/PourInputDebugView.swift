//
//  PourInputDebugView.swift
//  Pourfect
//
//  DEBUG only. Shows the input half working without the Metal simulation: the cup outline,
//  where the stream lands (white = floats, brown = dives), the fingertip, the live numbers,
//  the gesture log, and the debug actions (level, reset, haptics, haptic–gyro probe).
//

#if DEBUG
import simd
import SwiftUI

struct PourInputDebugView: View {
    @State private var session: PourSession
    @State private var haptics: PourHaptics
    @State private var driver = DebugStepDriver()
    @State private var probe = HapticGyroProbe()
    @State private var fingertip: CGPoint?

    init() {
        let haptics = PourHaptics()
        _haptics = State(initialValue: haptics)
        _session = State(initialValue: PourSession(motion: CupMotionSources.makeDefault(), haptics: haptics))
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .topLeading) {
                cupCanvas
                PourTouchSurface { event in
                    fingertip = event.phase == .ended || event.phase == .cancelled ? nil : event.samples.last?.location
                    session.handleTouch(event)
                }
                readout
                    .padding()
                    .allowsHitTesting(false)
                controls
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                    .padding()
                if let tiltSource = session.motion as? DebugTiltSource {
                    DebugTiltPad(source: tiltSource)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                        .padding()
                }
            }
            .onAppear { session.geometry = .fitting(proxy.size) }
            .onChange(of: proxy.size) { session.geometry = .fitting(proxy.size) }
        }
        .background(Color(.systemBackground))
        .onAppear {
            session.start()
            driver.start(session)
        }
        .onDisappear {
            driver.stop()
            session.stop()
            haptics.shutDown()
        }
    }

    private var cupCanvas: some View {
        Canvas { context, _ in
            let geometry = session.geometry
            let step = session.latestStep
            let cupRect = CGRect(
                x: geometry.center.x - geometry.radius, y: geometry.center.y - geometry.radius,
                width: geometry.radius * 2, height: geometry.radius * 2
            )
            context.fill(Path(ellipseIn: cupRect), with: .color(Color(red: 0.32, green: 0.19, blue: 0.10)))
            context.stroke(Path(ellipseIn: cupRect), with: .color(.secondary), lineWidth: 2)

            // Liquid pools toward gravity: a mark shows the cup's low side.
            let lean = SIMD2(step.pose.gravity.x, step.pose.gravity.y)
            if simd_length(lean) > 0.01 {
                let low = geometry.viewPoint(fromCup: simd_normalize(lean) * 0.92)
                context.fill(Path(ellipseIn: CGRect(x: low.x - 5, y: low.y - 5, width: 10, height: 10)), with: .color(.orange))
            }

            let impact = geometry.viewPoint(fromCup: step.jet.impact)
            if step.jet.isPouring {
                let radius = max(CGFloat(step.jet.streamRadius) * geometry.radius, 3)
                let foam = Double(step.jet.floatFraction)
                let color = Color(red: 0.55 + 0.45 * foam, green: 0.40 + 0.58 * foam, blue: 0.28 + 0.68 * foam)
                context.fill(Path(ellipseIn: CGRect(x: impact.x - radius, y: impact.y - radius, width: radius * 2, height: radius * 2)), with: .color(color))
                if step.jet.sinkStrength > 0.05 {
                    let ring = radius + 6
                    context.stroke(
                        Path(ellipseIn: CGRect(x: impact.x - ring, y: impact.y - ring, width: ring * 2, height: ring * 2)),
                        with: .color(.red.opacity(Double(step.jet.sinkStrength))), lineWidth: 2
                    )
                }
            }
            if let fingertip {
                var line = Path()
                line.move(to: fingertip)
                line.addLine(to: impact)
                context.stroke(line, with: .color(.secondary.opacity(0.6)), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                context.stroke(
                    Path(ellipseIn: CGRect(x: fingertip.x - 18, y: fingertip.y - 18, width: 36, height: 36)),
                    with: .color(.secondary), lineWidth: 1
                )
            }
        }
        .accessibilityHidden(true)
    }

    private var readout: some View {
        let state = session.debugState
        return VStack(alignment: .leading, spacing: 2) {
            row("Fill", state.fillFraction * 100, unit: "%", digits: 0)
            row("Tilt", state.tiltDegrees, unit: "°", digits: 0)
            row("Height", state.height * 100, unit: "cm", digits: 1)
            row("Flow", state.flowRate, unit: "mL/s", digits: 1)
            row("Float", state.floatFraction, unit: "", digits: 2)
            row("Sink", state.sinkStrength, unit: "", digits: 2)
            row("Speed", state.surfaceSpeed, unit: "r/s", digits: 1)
            Text(session.gestureLog.summary.isEmpty ? "–" : session.gestureLog.summary)
                .font(.caption.monospaced())
                .lineLimit(3)
            if session.isFull {
                Text("Cup full").font(.caption.bold())
            }
        }
        .font(.caption.monospacedDigit())
        .padding(8)
        .background(.ultraThinMaterial, in: .rect(cornerRadius: 8))
    }

    private func row(_ label: String, _ value: Float, unit: String, digits: Int) -> some View {
        HStack(spacing: 4) {
            Text(label).foregroundStyle(.secondary)
            Text(value, format: .number.precision(.fractionLength(digits)))
            Text(unit).foregroundStyle(.secondary)
        }
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 8) {
            if case .finished(let report) = probe.state {
                Text(report.summary).font(.caption2).padding(8)
                    .background(.ultraThinMaterial, in: .rect(cornerRadius: 8))
                    .onTapGesture { probe.dismiss() }
            } else if case .measuring(let message) = probe.state {
                Text(message).font(.caption)
            } else if case .failed(let message) = probe.state {
                Text(message).font(.caption).onTapGesture { probe.dismiss() }
            }
            HStack {
                Button("Level", systemImage: "level") { session.calibrateLevel() }
                Button("Reset", systemImage: "arrow.counterclockwise") { session.reset() }
                Toggle("Haptics", systemImage: "iphone.radiowaves.left.and.right", isOn: $haptics.isEnabled)
                    .toggleStyle(.button)
            }
            Button("Haptic–gyro probe", systemImage: "waveform.path.ecg") {
                Task { await probe.run(haptics: haptics) }
            }
            .disabled(probe.isRunning)
        }
        .buttonStyle(.bordered)
        .labelStyle(.iconOnly)
    }
}

#Preview {
    PourInputDebugView()
}
#endif
