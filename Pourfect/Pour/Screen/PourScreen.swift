//
//  PourScreen.swift
//  Pourfect
//
//  The pour: the phone is the cup and a finger is the milk. Every pour is guided and has two
//  stages (DECISIONS "Guided two-stage pour"): fill the base, then draw the pattern move by
//  move along guide lines on the coffee. The cup fills the screen; Close, the pattern's name
//  and Start over float at the top, and the panel saying what to do now sits at the bottom.
//  When the pour ends it is scored, its picture rendered, the pour recorded, and the result
//  card slides up.
//
//  A drill (`PourRequest.isDrill`) records the pour with `drillTarget`.
//
//  DEBUG: the stats readout, haptic–gyro probe and Set level come back with the
//  `-pourDebugTools YES` launch argument or by long-pressing Start over. In the Simulator the
//  sticky tilt pad stands in for motion (double-tap it to level).
//

import Metal
import SwiftUI

struct PourScreen: View {
    let request: PourRequest

    @Environment(PracticeStore.self) private var store
    @Environment(AppRouter.self) private var router
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    @State private var session: GuidedPourSession
    @State private var haptics: PourHaptics
    @State private var simulation: PourSimulation?
    @State private var stats: SimulationStats = .zero
    @State private var card: ResultCardModel?
    /// PNG of the finished cup, for Save to Photos.
    @State private var cupImage: Data?
    @State private var photoState: PhotoSaveState = .idle
    /// How far down the floating buttons reach, so the result card never covers Close.
    @State private var topBarBottom: CGFloat = 0
    /// Height of the guide panel, so the DEBUG tilt pad sits above it.
    @State private var panelHeight: CGFloat = 0
    /// Bumped by every reset, so work still running for an old cup is dropped.
    @State private var cupGeneration = 0
    #if DEBUG
    @State private var showsDebugTools = UserDefaults.standard.bool(forKey: "pourDebugTools")
    #endif

    private let quality: SimulationQuality

    init(request: PourRequest, settings: PracticeSettings) {
        self.request = request
        let haptics = PourHaptics(isEnabled: settings.hapticsEnabled)
        _haptics = State(initialValue: haptics)
        let motion = CupMotionSources.makeDefault(calibration: settings.cupLevelCalibration)
        _session = State(initialValue: GuidedPourSession(choreography: .of(request.pattern),
                                                         motion: motion, haptics: haptics))
        quality = MTLCreateSystemDefaultDevice().map(SimulationQuality.recommended(for:)) ?? .reduced
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .topLeading) {
                PourMetalView(
                    stepSource: session,
                    quality: quality,
                    backgroundColor: backgroundRGB,
                    onStats: { stats = $0 },
                    onReady: { result in
                        if case .success(let sim) = result { simulation = sim }
                    }
                )
                .accessibilityLabel("Cup of espresso, \(titleText)")
                .accessibilityHint("Touch and drag to pour milk. Tilt the phone to tilt the cup.")

                if card == nil {
                    GuidedTargetView(session: session)
                        .transition(.opacity)
                }

                PourStreamView(session: session)

                PourTouchSurface { event in
                    session.handleTouch(event)
                }

                #if DEBUG
                if let tiltSource = session.motion as? DebugTiltSource, card == nil {
                    DebugTiltPad(source: tiltSource)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                        .padding()
                        .padding(.bottom, proxy.safeAreaInsets.bottom + panelHeight)
                }
                #endif
            }
            .onAppear { session.geometry = .fitting(proxy.size) }
            .onChange(of: proxy.size) { session.geometry = .fitting(proxy.size) }
        }
        .ignoresSafeArea()
        .overlay(alignment: .top) { topBar }
        .overlay(alignment: .bottom) {
            if let card {
                PourResultCard(model: card, photoState: photoState, canSavePhoto: cupImage != nil,
                               hapticsEnabled: store.settings.hapticsEnabled,
                               pourAgain: resetCup, saveToPhotos: saveToPhotos)
                    .padding(.bottom, 8)
                    // Always sit at the bottom, under the cup, and stop below Close; a card
                    // taller than that (the largest text sizes) scrolls.
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .padding(.top, topBarBottom + 8)
                    // Centre under the cup, which spans the full width; on iPhone Duo the
                    // right inset is the camera column, clear of the card at the bottom.
                    .ignoresSafeArea(.container, edges: .horizontal)
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            } else {
                GuidedPourPanel(session: session)
                    .padding(.bottom, 8)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { panelHeight = $0 }
                    .transition(.opacity)
            }
        }
        .background(Brand.background)
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .onAppear { session.start() }
        .task {
            let art = await GuidedPourArtCache.shared.art(for: session.choreography,
                                                          side: GuidedPourArtCache.side(for: quality))
            session.setArt(art)
        }
        .onChange(of: session.hud.ending) { _, ending in
            if ending != nil { finishPour() }
        }
        .onDisappear {
            session.stop()
            haptics.shutDown()
        }
    }

    // MARK: Chrome

    private var titleText: String {
        request.isDrill ? "Drill: \(request.pattern.displayName)" : request.pattern.displayName
    }

    private var topBar: some View {
        HStack {
            Button("Close", systemImage: "xmark", action: router.endPour)
                .pourChromeButton()

            Spacer()

            // The result card names the pattern itself once the pour ends.
            if card == nil {
                Text(titleText)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .brandFloatingCapsule()
                    .accessibilityAddTraits(.isHeader)
            }

            Spacer()

            startOverButton
                .opacity(card == nil ? 1 : 0)
                .disabled(card != nil)
                .accessibilityHidden(card != nil)
        }
        .padding(.horizontal)
        .padding(.top, 8)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { topBarBottom = $0 }
        .overlay(alignment: .topLeading) {
            #if DEBUG
            if showsDebugTools {
                PourDebugTools(session: session, stats: stats, haptics: haptics)
                    .padding(.top, 60)
                    .padding(.horizontal)
            }
            #endif
        }
    }

    private var startOverButton: some View {
        Button("Start over", systemImage: "arrow.counterclockwise", action: resetCup)
            .pourChromeButton()
            .accessibilityHint("Empties the cup without counting this pour.")
            #if DEBUG
            .contextMenu {
                Toggle("Debug tools", systemImage: "gauge.with.dots.needle.33percent", isOn: $showsDebugTools)
            }
            #endif
    }

    /// The brand background in this colour scheme, as the renderer's sRGB triple.
    private var backgroundRGB: SIMD3<Float> {
        var environment = EnvironmentValues()
        environment.colorScheme = colorScheme
        let resolved = Brand.background.resolve(in: environment)
        return SIMD3(resolved.red, resolved.green, resolved.blue)
    }

    // MARK: Actions

    /// Back to a fresh cup. Never records anything: an unfinished pour is discarded, and a
    /// finished one was already recorded when it ended.
    private func resetCup() {
        cupGeneration += 1
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .smooth) {
            card = nil
        }
        cupImage = nil
        photoState = .idle
        session.reset()
        simulation?.reset()
    }

    /// Scores the pour from how the hand followed the guide, renders the cup's picture,
    /// records it, and shows the card.
    private func finishPour() {
        let engine = session.engine
        let result = GuidedPourScore(engine: engine).result(for: engine)
        let generation = cupGeneration
        let drillTarget = request.drillTarget
        Task {
            let image = await simulation?.renderCupPNG()
            guard generation == cupGeneration else { return }
            let outcome = try? store.record(result, drillTarget: drillTarget, image: image)
            cupImage = image
            photoState = .idle
            withAnimation(reduceMotion ? .easeOut(duration: 0.25) : Brand.Motion.cardEntrance) {
                card = ResultCardModel(result: result, outcome: outcome, drillTarget: drillTarget)
            }
        }
    }

    private func saveToPhotos() {
        guard let cupImage, photoState.allowsSaving else { return }
        photoState = .saving
        Task {
            let state = await CupPhotoSaver.save(png: cupImage)
            photoState = state
        }
    }
}

#Preview {
    let store = PracticeStore.preview()
    PourScreen(request: .pour(.heart), settings: store.settings)
        .environment(store)
        .environment(AppRouter())
}

#Preview("Drill") {
    let store = PracticeStore.preview()
    PourScreen(request: .drill(.heart), settings: store.settings)
        .environment(store)
        .environment(AppRouter())
}
