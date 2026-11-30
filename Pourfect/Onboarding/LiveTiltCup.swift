//
//  LiveTiltCup.swift
//  Pourfect
//
//  The brand cup, tilting with the phone every frame. Direct manipulation, so it follows
//  the hand even with Reduce Motion on. In a DEBUG Simulator build the tilt pad drives it.
//

import SwiftUI

struct LiveTiltCup: View {
    let hold: LiveCupHold

    var body: some View {
        TimelineView(.animation) { _ in
            EspressoCupView(tilt: hold.tilt)
        }
        .overlay(alignment: .bottomTrailing) {
            #if DEBUG
            if let pad = hold.source as? DebugTiltSource {
                DebugTiltPad(source: pad, diameter: 84)
                    .offset(x: 24, y: 12)
            }
            #endif
        }
        .accessibilityElement()
        .accessibilityLabel("A cup of espresso that tilts as you tilt the phone")
    }
}
