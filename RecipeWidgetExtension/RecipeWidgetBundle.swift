//
//  RecipeWidgetBundle.swift
//  RecipeWidgetExtension
//

import SwiftUI
import WidgetKit

@main
struct RecipeWidgetBundle: WidgetBundle {
    var body: some Widget {
        RandomRecipeWidget()
        CookTimerLiveActivity()
    }
}
