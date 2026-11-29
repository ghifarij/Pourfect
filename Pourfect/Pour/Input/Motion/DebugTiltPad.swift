//
//  DebugTiltPad.swift
//  Pourfect
//
//  DEBUG only. A small joystick that tilts the cup in the Simulator.
//  It is sticky: the knob stays where you leave it, because the Simulator has one pointer
//  and you need it free to pour. Double-tap to level.
//  Only its own circle takes touches, so it never steals a pour touch.
//

#if DEBUG
import SwiftUI

struct DebugTiltPad: View {
    var source: DebugTiltSource
    var diameter: CGFloat = 112

    private let knobDiameter: CGFloat = 30

    var body: some View {
        ZStack {
            Circle()
                .fill(.ultraThinMaterial)
            Circle()
                .strokeBorder(.secondary.opacity(0.5), lineWidth: 1)
            Path { path in
                path.move(to: CGPoint(x: diameter / 2, y: 8))
                path.addLine(to: CGPoint(x: diameter / 2, y: diameter - 8))
                path.move(to: CGPoint(x: 8, y: diameter / 2))
                path.addLine(to: CGPoint(x: diameter - 8, y: diameter / 2))
            }
            .stroke(.secondary.opacity(0.4), lineWidth: 1)
            Circle()
                .fill(.tint)
                .frame(width: knobDiameter, height: knobDiameter)
                .offset(knobOffset)
            Text(source.requestedTiltDegrees, format: .number.precision(.fractionLength(0)))
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.secondary)
                .offset(y: diameter / 2 - 14)
        }
        .frame(width: diameter, height: diameter)
        .contentShape(.circle)
        .gesture(dragGesture)
        .onTapGesture(count: 2) {
            source.stick = .zero
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Debug cup tilt")
        .accessibilityValue("\(Int(source.requestedTiltDegrees.rounded())) degrees toward you")
        .accessibilityAdjustableAction { direction in
            // Adjusts the tilt toward the bottom of the screen, the usual pouring tilt.
            let step: Float = 0.1
            switch direction {
            case .increment: source.stick.y = max(source.stick.y - step, -1)
            case .decrement: source.stick.y = min(source.stick.y + step, 0)
            @unknown default: break
            }
        }
    }

    private var travel: CGFloat { (diameter - knobDiameter) / 2 }

    private var knobOffset: CGSize {
        CGSize(width: CGFloat(source.stick.x) * travel, height: -CGFloat(source.stick.y) * travel)
    }

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 2, coordinateSpace: .local)
            .onChanged { value in
                let dx = (value.location.x - diameter / 2) / travel
                let dy = (value.location.y - diameter / 2) / travel
                // Screen y grows downward; cup space +y is the top of the screen.
                source.stick = SIMD2(Float(dx), Float(-dy))
            }
    }
}

#Preview {
    DebugTiltPad(source: DebugTiltSource())
        .padding()
}
#endif
