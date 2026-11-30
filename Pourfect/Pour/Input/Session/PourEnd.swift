//
//  PourEnd.swift
//  Pourfect
//
//  When a pour is over (DECISIONS "Pour end and result card"): the finger lifts after the
//  cut-through, or the cup is full. A lift without a cut is a pause, not the end.
//

nonisolated enum PourEndReason: Sendable, Equatable {
    case liftAfterCut
    case cupFull
}

nonisolated enum PourEndDetector {
    /// The reason the pour is over, or nil while it goes on.
    static func reason(log: GestureLog, isFull: Bool) -> PourEndReason? {
        if isFull { return .cupFull }
        guard let last = log.events.last, last.token == .lift else { return nil }
        return log.events.dropLast().contains { $0.token == .cutThrough } ? .liftAfterCut : nil
    }
}
