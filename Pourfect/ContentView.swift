//
//  ContentView.swift
//  Pourfect
//
//  Created by Afga Ghifari on 29/11/26.
//

import SwiftUI

struct ContentView: View {
    var body: some View {
        #if DEBUG
        // Debug launch arguments: -pourPlayground YES (scripted pours), -exportReferencePours YES.
        if UserDefaults.standard.bool(forKey: "exportReferencePours") {
            ReferencePourExportView()
        } else if UserDefaults.standard.bool(forKey: "pourPlayground") {
            SimulationPlayground()
        } else {
            PourPrototypeScreen()
        }
        #else
        PourPrototypeScreen()
        #endif
    }
}

#Preview {
    ContentView()
}
