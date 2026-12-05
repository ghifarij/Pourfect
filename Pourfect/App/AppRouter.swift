//
//  AppRouter.swift
//  Pourfect
//
//  Where the app is: the navigation path under Home (Gallery, Settings) and the pour, if one
//  is on screen. One instance lives in the environment; read it with
//  `@Environment(AppRouter.self)`.
//
//  The pour is a full-screen cover rather than a pushed screen, so no navigation chrome or
//  edge-swipe can interfere with a pouring finger, and the bars are simply not there.
//

import Observation

@Observable
final class AppRouter {
    /// Screens pushed on Home.
    var path: [AppRoute] = []
    /// The pour on screen, or nil. Bound to the root's full-screen cover.
    var pour: PourRequest?

    init(path: [AppRoute] = [], pour: PourRequest? = nil) {
        self.path = path
        self.pour = pour
    }

    /// Home's cup: the guided pour of `pattern`, the one picked above the cup. It counts
    /// toward that pattern's mastery.
    func startPour(_ pattern: Pattern) {
        pour = .pour(pattern)
    }

    #if DEBUG
    /// DEBUG (`-startPour free`): the parked free pour.
    func startFreePour() {
        pour = .free()
    }
    #endif

    /// A gallery tile, the detail card's **Tutorial** button or Home's first-time hint: the
    /// step-by-step guided pour of `pattern`. When the pour screen closes, the user is back
    /// where they started (the gallery stays pushed). Call it while no sheet is up: dismiss a
    /// sheet first, for example from its `onDismiss`.
    func startTutorial(_ pattern: Pattern) {
        pour = .tutorial(pattern)
    }

    /// Closes the pour screen. A pour that already ended is recorded; one still in progress
    /// is discarded.
    func endPour() {
        pour = nil
    }

    func showGallery() {
        show(.gallery)
    }

    func showSettings() {
        show(.settings)
    }

    /// Back to Home from anywhere.
    func popToHome() {
        path.removeAll()
    }

    /// Pushes `route` unless it is already on top, so a double tap doesn't stack two copies.
    private func show(_ route: AppRoute) {
        guard path.last != route else { return }
        path.append(route)
    }
}
