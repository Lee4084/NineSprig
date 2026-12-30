//
//  NineSprigApp.swift
//  NineSprig
//
//  Created by mac on 2026/12/29.
//

import SwiftUI

@main
struct NineSprigApp: App {
    init() {
        #if DEBUG
        NineSprigAssetCheck.verify(in: .main)
        NineSprigAssetCheck.verify(in: .main, all: true)
        #endif
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
