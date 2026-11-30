//
//  AppRoute.swift
//  Pourfect
//
//  The screens Home pushes (DECISIONS "Navigation (Fuely pattern)"): both get a back button.
//  The pour itself is not a route; it covers the whole screen (see `AppRouter.pour`).
//

nonisolated enum AppRoute: Hashable, Sendable {
    case gallery
    case settings
}
