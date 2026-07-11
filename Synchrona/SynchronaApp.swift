//
//  SynchronaApp.swift
//  Synchrona
//
//  Created by kai on 30.07.25.
//

import SwiftUI

@main
struct SynchronaApp: App {
    init() {
        FontLoader.registerAll()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .tint(Theme.meridian)
        }
    }
}
