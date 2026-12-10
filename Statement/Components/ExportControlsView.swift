//
//  ExportControlsView.swift
//  Statement
//
//  Created by Stef Kors on 09/05/2023.
//

import SwiftUI
import UniformTypeIdentifiers

struct ExportControlsView: View {
    @EnvironmentObject private var inspector: InspectorModel
    @Environment(\.editorImage) private var editorImage

    @State private var isSaving: Bool = false
    @State private var isRendering: Bool = false
    @State private var exportType: UTType = .png
    @State private var quality: Double = 0.9
    @State private var document = ImageDocument(data: Data())
    @State private var errorMessage: String?

    private var supportsQuality: Bool { exportType == .jpeg || exportType == .heic }

    var body: some View {
        Section("Export Options") {
            Picker(selection: $exportType) {
                ForEach(Renderer.exportTypes, id: \.identifier) { type in
                    Text(type.preferredFilenameExtension ?? type.identifier)
                        .tag(type)
                }
            } label: {
                Text("File Type")
            }

            if supportsQuality {
                HStack {
                    Text("Quality")
                    Slider(value: $quality, in: 0.1...1)
                }
            }

            SuccessEmojiButton(label: isRendering ? "Rendering…" : "Export Photo") {
                render()
            }
            .disabled(isRendering || editorImage == nil)
            .fileExporter(
                isPresented: $isSaving,
                document: document,
                contentType: exportType,
                defaultFilename: "edited-image"
            ) { result in
                if case .failure(let error) = result {
                    errorMessage = error.localizedDescription
                }
            }
            .alert("Export failed", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    /// Full-resolution render + encode happens here, once, off the main thread.
    private func render() {
        guard let image = editorImage, !isRendering else { return }
        let settings = inspector.settings
        let type = exportType
        let quality = quality
        isRendering = true
        Task {
            defer { isRendering = false }
            do {
                let ci = image.ciImage
                let data = try await Task.detached(priority: .userInitiated) {
                    try Renderer.export(ci, settings: settings, as: type, quality: quality)
                }.value
                document = ImageDocument(data: data)
                isSaving = true
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}

struct ExportControlsView_Previews: PreviewProvider {
    static var previews: some View {
        ExportControlsView()
    }
}
