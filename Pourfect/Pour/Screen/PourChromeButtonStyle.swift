//
//  PourChromeButtonStyle.swift
//  Pourfect
//
//  The pour screen's few floating buttons (close, start over): round, icon-only, at least
//  44 pt. Liquid Glass on iOS 26 and later; a material circle before that.
//

import SwiftUI

extension View {
    func pourChromeButton() -> some View {
        modifier(PourChromeButtonModifier())
    }
}

private struct PourChromeButtonModifier: ViewModifier {
    func body(content: Content) -> some View {
        let base = content
            .labelStyle(.iconOnly)
            .font(.title3.weight(.semibold))
            .controlSize(.large)
            .buttonBorderShape(.circle)
        if #available(iOS 26, *) {
            base.buttonStyle(.glass)
        } else {
            base.buttonStyle(.bordered)
                .tint(.primary)
                .background(.regularMaterial, in: .circle)
        }
    }
}
