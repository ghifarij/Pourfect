//
//  PourPrototypeScreen.swift
//  Pourfect
//
//  Step 1 prototype: one bare screen where the phone is the cup and a finger is the milk.
//  Wires the input half (PourSession) to the simulation half (PourMetalView).
//  Debug readouts and actions are DEBUG-only.
//

import Metal
import simd
import SwiftUI

struct PourPrototypeScreen: View {
    @State private var session: PourSession
    @State private var haptics: PourHaptics
    @State private var simulation: PourSimulation?
    @State private var stats: SimulationStats = .zero
    @State private var fingertip: CGPoint?
    @State private var showsHUD = true
    @State private var result: PourResult?
    /// "Heart 2 / 3" for the pour just recorded, or nil when it counts for no pattern.
    @State private var progressLine: String?
    /// Bumped by every reset, so a recognition still running for an old cup is dropped.
    @State private var cupGeneration = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(PracticeStore.self) private var store: PracticeStore?
    #if DEBUG
    @State private var probe = HapticGyroProbe()
    #endif

    private let quality: SimulationQuality

    init() {
        let haptics = PourHaptics()
        _haptics = State(initialValue: haptics)
        _session = State(initialValue: PourSession(motion: CupMotionSources.makeDefault(), haptics: haptics))
        quality = MTLCreateSystemDefaultDevice().map(SimulationQuality.recommended(for:)) ?? .reduced
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .topLeading) {
                PourMetalView(
                    stepSource: session,
                    quality: quality,
                    onStats: { stats = $0 },
                    onReady: { result in
                        if case .success(let sim) = result { simulation = sim }
                    }
                )
                .accessibilityLabel("Cup of espresso")
                .accessibilityHint("Touch and drag to pour milk. Tilt the phone to tilt the cup.")

                stream
                    .allowsHitTesting(false)

                PourTouchSurface { event in
                    fingertip = (event.phase == .ended || event.phase == .cancelled) ? nil : event.samples.last?.location
                    session.handleTouch(event)
                }

                if showsHUD {
                    readout
                        .padding()
                        .allowsHitTesting(false)
                }

                controls
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                    .padding()

                #if DEBUG
                if let tiltSource = session.motion as? DebugTiltSource {
                    DebugTiltPad(source: tiltSource)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                        .padding()
                }
                #endif

                if let result {
                    PourResultOverlay(result: result, progressLine: progressLine, pourAgain: resetCup)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                        .padding(.bottom, 40)
                        .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(reduceMotion ? nil : .smooth, value: result)
            .onAppear { session.geometry = .fitting(proxy.size) }
            .onChange(of: proxy.size) { session.geometry = .fitting(proxy.size) }
        }
        .ignoresSafeArea()
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .onAppear { session.start() }
        .onChange(of: session.endReason) { _, reason in
            if reason != nil { recognizePour() }
        }
        .onDisappear {
            session.stop()
            haptics.shutDown()
        }
    }

    /// The milk stream seen from above: a small glossy column where it meets the surface.
    private var stream: some View {
        Canvas { context, _ in
            let step = session.latestStep
            guard step.jet.isPouring else { return }
            let geometry = session.geometry
            let center = geometry.viewPoint(fromCup: step.jet.impact)
            let radius = max(CGFloat(step.jet.streamRadius) * geometry.radius * 0.55, 2.5)
            let rect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
            context.drawLayer { layer in
                layer.addFilter(.shadow(color: .black.opacity(0.25), radius: 3, x: 1, y: 2))
                layer.fill(
                    Path(ellipseIn: rect),
                    with: .radialGradient(
                        Gradient(colors: [.white, Color(white: 0.93), Color(white: 0.85)]),
                        center: CGPoint(x: center.x - radius * 0.35, y: center.y - radius * 0.35),
                        startRadius: 0, endRadius: radius * 1.3
                    )
                )
            }
        }
        .accessibilityHidden(true)
    }

    private func resetCup() {
        cupGeneration += 1
        result = nil
        progressLine = nil
        session.reset()
        simulation?.reset()
    }

    #if DEBUG
    /// Keeps the last ended pour as Documents/last-pour.pfoam (same format as the test
    /// fixtures), so real pours can be pulled off a device or the Simulator to calibrate recognition.
    private static func saveForCalibration(_ snapshot: FoamSnapshot) {
        guard let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
        let small = snapshot.width % ReferencePourExporter.fixtureResolution == 0
            ? snapshot.downsampled(by: snapshot.width / ReferencePourExporter.fixtureResolution) : snapshot
        try? small.encoded().write(to: documents.appending(path: "last-pour.pfoam"))
    }
    #endif

    /// Reads the final foam field and recognises it off the main actor.
    private func recognizePour() {
        guard let simulation else { return }
        let generation = cupGeneration
        let log = session.gestureLog
        Task {
            let snapshot = await simulation.snapshotFoam()
            #if DEBUG
            Self.saveForCalibration(snapshot)
            #endif
            let evaluated = await Task.detached(priority: .userInitiated) {
                PatternRecognizer.evaluate(snapshot, log: log)
            }.value
            guard generation == cupGeneration else { return }
            progressLine = recordPour(evaluated)
            result = evaluated
        }
    }

    /// Saves the finished pour (streak, mastery) and returns its progress line.
    private func recordPour(_ result: PourResult) -> String? {
        guard let store else { return nil }
        do {
            return try store.record(result).progressLine
        } catch {
            return nil
        }
    }

    private var readout: some View {
        let state = session.debugState
        return VStack(alignment: .leading, spacing: 2) {
            row("FPS", Float(stats.framesPerSecond), unit: "", digits: 0)
            row("p95", Float(stats.p95FrameMilliseconds), unit: "ms", digits: 1)
            if let sim = stats.simulationGPUMilliseconds {
                row("Sim GPU", Float(sim), unit: "ms", digits: 2)
            }
            row("Frame GPU", Float(stats.frameGPUMilliseconds), unit: "ms", digits: 2)
            Text("Thermal \(thermalLabel)").foregroundStyle(.secondary)
            Divider()
            row("Fill", state.fillFraction * 100, unit: "%", digits: 0)
            row("Tilt", state.tiltDegrees, unit: "°", digits: 0)
            row("Height", state.height * 100, unit: "cm", digits: 1)
            row("Flow", state.flowRate, unit: "mL/s", digits: 1)
            row("Float", state.floatFraction, unit: "", digits: 2)
            row("Sink", state.sinkStrength, unit: "", digits: 2)
            Text(session.gestureLog.summary.isEmpty ? "–" : session.gestureLog.summary)
                .font(.caption2.monospaced())
                .lineLimit(4)
                .fixedSize(horizontal: false, vertical: true)
            if session.isFull {
                Text("Cup full").font(.caption.bold())
            }
        }
        .font(.caption2.monospacedDigit())
        .padding(8)
        .frame(width: 170, alignment: .leading)
        .background(.regularMaterial, in: .rect(cornerRadius: 10))
        .padding(.top, 40)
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

    private var controls: some View {
        VStack(alignment: .leading, spacing: 8) {
            #if DEBUG
            switch probe.state {
            case .finished(let report):
                Text(report.summary).font(.caption2).padding(8)
                    .background(.ultraThinMaterial, in: .rect(cornerRadius: 8))
                    .onTapGesture { probe.dismiss() }
            case .measuring(let message):
                Text(message).font(.caption)
            case .failed(let message):
                Text(message).font(.caption).onTapGesture { probe.dismiss() }
            default:
                EmptyView()
            }
            #endif
            HStack {
                Button("New cup", systemImage: "arrow.counterclockwise", action: resetCup)
                Button("Set level", systemImage: "level") { session.calibrateLevel() }
                Toggle("Haptics", systemImage: "iphone.radiowaves.left.and.right", isOn: $haptics.isEnabled)
                    .toggleStyle(.button)
                Toggle("Stats", systemImage: "gauge.with.dots.needle.33percent", isOn: $showsHUD)
                    .toggleStyle(.button)
                #if DEBUG
                Button("Haptic–gyro probe", systemImage: "waveform.path.ecg") {
                    Task { await probe.run(haptics: haptics) }
                }
                .disabled(probe.isRunning)
                #endif
            }
        }
        .buttonStyle(.bordered)
        .labelStyle(.iconOnly)
        .padding(.bottom, 20)
    }
}

#Preview {
    PourPrototypeScreen()
}
