//
//  StatementApp.swift
//  Statement
//
//  Created by Stef Kors on 08/05/2023.
//


// make use of:
// https://github.com/danwood/SwiftUICoreImage

import SwiftUI

@main
struct StatementApp: App {
    @StateObject var model = Model()
    @StateObject var inspector = InspectorModel()

    #if DEBUG
    init() {
        guard let state = ScreenshotState.current else { return }
        ScreenshotWindow.setAppearance()
        _model = StateObject(wrappedValue: state.model())
        _inspector = StateObject(wrappedValue: state.inspector())
    }
    #endif

    var body: some Scene {
        WindowGroup("Statement") {
            ContentView()
                .environmentObject(model)
                .environmentObject(inspector)
                .buttonStyle(.regularButtonStyle)
                .navigationTitle("Statement")
                #if DEBUG
                .task { await ScreenshotState.present() }
                #endif
        }
        .windowStyle(.titleBar)
        .windowToolbarStyle(.unified(showsTitle: true))
    }
}
