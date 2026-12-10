//
//  HistogramStackView.swift
//  Statement
//
//  Created by Stef Kors on 13/07/2023.
//

import SwiftUI

struct HistogramStackView: View {
    let image: EditorImage
    @EnvironmentObject private var inspector: InspectorModel

    @State private var original: Histogram?
    @State private var edited: Histogram?

    var body: some View {
        VStack {
            HistogramView(data: edited, channelOpacity: 0.5, blendMode: .multiply)
            HistogramView(data: original, channelOpacity: 0.5, blendMode: .multiply)
        }
        .frame(height: 200)
        // Original only changes with the image.
        .task(id: image.id) {
            let preview = image.preview
            original = await Task.detached(priority: .utility) { Renderer.histogram(of: preview) }.value
        }
        // Edited histogram: debounced, cancelled automatically when settings change again.
        .task(id: inspector.settings) {
            try? await Task.sleep(for: .milliseconds(80))
            guard !Task.isCancelled else { return }
            let preview = image.preview
            let settings = inspector.settings
            edited = await Task.detached(priority: .utility) {
                Renderer.histogram(of: EditPipeline.apply(preview, settings: settings))
            }.value
        }
    }
}
