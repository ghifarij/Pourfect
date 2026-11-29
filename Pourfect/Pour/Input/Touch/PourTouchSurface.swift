//
//  PourTouchSurface.swift
//  Pourfect
//
//  The finger is the milk stream. A UIKit view forwards raw touches (with coalesced
//  touches for a smooth path, and `majorRadius`) because SwiftUI gestures expose neither.
//  Single touch only: extra fingers are ignored.
//

import SwiftUI

struct PourTouchSurface: UIViewRepresentable {
    var onTouch: (PourTouchEvent) -> Void

    func makeUIView(context: Context) -> PourTouchView {
        let view = PourTouchView()
        view.onTouch = onTouch
        return view
    }

    func updateUIView(_ view: PourTouchView, context: Context) {
        view.onTouch = onTouch
    }
}

final class PourTouchView: UIView {
    var onTouch: ((PourTouchEvent) -> Void)?

    /// The one finger that is pouring. Other fingers are ignored until it lifts.
    private var activeTouch: UITouch?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = false
        isExclusiveTouch = false
        backgroundColor = .clear
        isOpaque = false
        isAccessibilityElement = true
        accessibilityLabel = String(localized: "Cup")
        accessibilityHint = String(localized: "Touch and hold to pour milk. Drag to move the stream.")
        accessibilityTraits = .allowsDirectInteraction
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("PourTouchView is created in code only.")
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard activeTouch == nil, let touch = touches.first else { return }
        activeTouch = touch
        onTouch?(PourTouchEvent(phase: .began, samples: [sample(touch)]))
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let activeTouch, touches.contains(activeTouch) else { return }
        let coalesced = event?.coalescedTouches(for: activeTouch) ?? [activeTouch]
        let samples = (coalesced.isEmpty ? [activeTouch] : coalesced).map(sample)
        onTouch?(PourTouchEvent(phase: .moved, samples: samples))
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        finish(touches, phase: .ended)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        finish(touches, phase: .cancelled)
    }

    private func finish(_ touches: Set<UITouch>, phase: PourTouchEvent.Phase) {
        guard let activeTouch, touches.contains(activeTouch) else { return }
        self.activeTouch = nil
        onTouch?(PourTouchEvent(phase: phase, samples: [sample(activeTouch)]))
    }

    private func sample(_ touch: UITouch) -> TouchSample {
        TouchSample(
            location: touch.location(in: self),
            majorRadius: Double(touch.majorRadius),
            timestamp: touch.timestamp
        )
    }
}
