//
//  StreakToolbarItem.swift
//  Pourfect
//
//  Home's top-left toolbar item: the streak. It is status, not a control, so on iOS 26 and
//  later it sits on the bar without the Liquid Glass capsule that marks a tappable button.
//

import SwiftUI

struct StreakToolbarItem: ToolbarContent {
    let streak: StreakDisplay

    var body: some ToolbarContent {
        if #available(iOS 26, *) {
            item.sharedBackgroundVisibility(.hidden)
        } else {
            item
        }
    }

    private var item: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            StreakToolbarLabel(streak: streak)
        }
    }
}
