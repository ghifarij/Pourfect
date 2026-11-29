//
//  SimulationPlayground.swift
//  Pourfect
//
//  Debug screen: replays scripted reference pours through the real simulation and renderer,
//  with live performance stats. Launch arguments (for screenshots):
//    -pourPattern monksHead|heart|rosetta   -pourHUD NO   -pourQuality standard|reduced
//

import SwiftUI
import Metal
import os

struct SimulationPlayground: View {
    @State private var pattern: ScriptedPattern
    @State private var source: ScriptedStepSource
    @State private var quality: SimulationQuality
    @State private var stats = SimulationStats.zero
    @State private var error: String?
    @State private var showsHUD: Bool
    @State private var simulation: PourSimulation?
    @State private var snapshotSummary: String?

    init() {
        let defaults = UserDefaults.standard
        let p = defaults.string(forKey: "pourPattern").flatMap(ScriptedPattern.init(rawValue:)) ?? .heart
        _pattern = State(initialValue: p)
        _source = State(initialValue: ScriptedStepSource(pattern: p))
        let q = defaults.string(forKey: "pourQuality").flatMap(SimulationQuality.init(rawValue:))
        _quality = State(initialValue: q ?? MTLCreateSystemDefaultDevice().map(SimulationQuality.recommended(for:)) ?? .reduced)
        _showsHUD = State(initialValue: defaults.object(forKey: "pourHUD") as? Bool ?? true)
    }

    var body: some View {
        ZStack {
            PourMetalView(stepSource: source, quality: quality, onStats: { stats = $0 }, onReady: { result in
                switch result {
                case .success(let sim): simulation = sim
                case .failure(let e): error = String(describing: e)
                }
            })
            .id(quality)
            .ignoresSafeArea()
            .task(id: ObjectIdentifier(source)) { await autoSnapshot() }

            if showsHUD {
                VStack(spacing: 12) {
                    statsView
                    Spacer()
                    controls
                }
                .padding()
            }
            if let error {
                ScrollView {
                    Text(error)
                        .font(.caption.monospaced())
                        .foregroundStyle(.red)
                        .padding()
                }
                .background(.background)
            }
        }
    }

    private var statsView: some View {
        let sim = stats.simulationGPUMilliseconds.map { String(format: "%.2f", $0) } ?? "n/a"
        return Text(String(format: "%.0f fps · %.0f steps/s · frame GPU %.2f ms · sim GPU %@ ms · p95 %.1f ms · %@",
                           stats.framesPerSecond, stats.stepsPerSecond, stats.frameGPUMilliseconds, sim,
                           stats.p95FrameMilliseconds, thermalName))
            .font(.caption2.monospaced())
            .padding(8)
            .background(.ultraThinMaterial, in: .rect(cornerRadius: 8))
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var thermalName: String {
        switch stats.thermalState {
        case .nominal: "nominal"
        case .fair: "fair"
        case .serious: "serious"
        case .critical: "critical"
        @unknown default: "?"
        }
    }

    private var controls: some View {
        VStack(spacing: 10) {
            Picker("Pattern", selection: $pattern) {
                ForEach(ScriptedPattern.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .onChange(of: pattern) { _, new in source = ScriptedStepSource(pattern: new) }

            HStack {
                Picker("Quality", selection: $quality) {
                    ForEach(SimulationQuality.allCases) { Text($0.rawValue.capitalized).tag($0) }
                }
                .pickerStyle(.segmented)
                Button("Snapshot") { Task { await takeSnapshot() } }
                    .buttonStyle(.bordered)
                Button("Pour again") { source = ScriptedStepSource(pattern: pattern) }
                    .buttonStyle(.borderedProminent)
            }
            if let snapshotSummary {
                Text(snapshotSummary).font(.caption.monospaced())
            }
        }
        .padding(10)
        .background(.ultraThinMaterial, in: .rect(cornerRadius: 12))
    }
}

extension SimulationPlayground {
    /// Reads the foam field back once (the recognition path) and summarises it.
    private func takeSnapshot() async {
        guard let simulation else { return }
        let s = await simulation.snapshotFoam()
        let c = s.foamCentroid()
        let summary = String(format: "%d² foam %.1f%% centroid (%.2f, %.2f)", s.width,
                             s.foamCoverage() * 100, c?.x ?? .nan, c?.y ?? .nan)
        snapshotSummary = summary
        // Leaf profile: foam along vertical lines either side of the axis (# = white). Each
        // run of # crossed is one leaf, so this counts rosetta leaves without eyeballing.
        for x: Float in [-0.3, -0.18, 0.18, 0.3] {
            let line = (0..<80).map { i -> Character in
                s.foam(at: SIMD2(x, -0.8 + 1.6 * Float(i) / 79)) > 0.5 ? "#" : "."
            }
            let runs = zip(line, [Character(".")] + line).filter { $0 == "#" && $1 == "." }.count
            Logger(subsystem: "Pourfect", category: "Simulation")
                .notice("FoamProfile x=\(x, privacy: .public) runs=\(runs, privacy: .public) \(String(line), privacy: .public)")
        }
        Logger(subsystem: "Pourfect", category: "Simulation").notice("FoamSnapshot \(summary, privacy: .public)")
    }

    /// `-pourSnapshotAt <seconds>`: snapshot automatically, for scripted verification.
    private func autoSnapshot() async {
        let delay = Double(UserDefaults.standard.string(forKey: "pourSnapshotAt") ?? "") ?? 0
        guard delay > 0 else { return }
        try? await Task.sleep(for: .seconds(delay))
        await takeSnapshot()
    }
}

#Preview {
    SimulationPlayground()
}
