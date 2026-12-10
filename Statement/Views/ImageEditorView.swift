//
//  ImageEditorView.swift
//  Statement
//
//  Created by Stef Kors on 08/05/2023.
//

import SwiftUI

private struct EditorImageKey: EnvironmentKey {
    static let defaultValue: EditorImage? = nil
}

extension EnvironmentValues {
    var editorImage: EditorImage? {
        get { self[EditorImageKey.self] }
        set { self[EditorImageKey.self] = newValue }
    }
}

struct ImageEditorView: View {
    @EnvironmentObject private var model: Model

    var body: some View {
        VStack(alignment: .leading) {
            if let image = model.imageState.image {
                ImageLayoutView(ciImage: image.preview, viewPreference: model.viewPreference)
                    .environment(\.editorImage, image)
                    .id(image.id)
            }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                OpenPhotosToolbarButtonView(selection: $model.imageSelection)
            }

            ToolbarItem(placement: .destructiveAction) {
                Button(role: .destructive) {
                    withAnimation(.spring()) {
                        model.imageSelection = nil
                    }
                } label: {
                    Label("Clean Selection", systemImage: "trash")
                }
                .foregroundStyle(.red)
            }
        }

        .scenePadding()

    }
}

struct ImageEditorView_Previews: PreviewProvider {
    static var previews: some View {
        ImageEditorView()
    }
}
