//
//  FilterView.swift
//  Statement
//
//  Created by Stef Kors on 12/07/2023.
//

import SwiftUI

struct FilterView: View {
    let filter: CubeData
    let isSelected: Bool

    @Environment(\.editorImage) private var editorImage
    @State private var thumbnail: NSImage?

    var body: some View {
        HStack(alignment: .center) {
            Group {
                if let thumbnail {
                    Image(nsImage: thumbnail).resizable()
                } else {
                    Rectangle().fill(.quaternary)
                }
            }
            .filterImageStyle(isSelected)

            Text(filter.name)
                .font(.caption2)
                .foregroundStyle(isSelected ? .primary : .secondary)

            Spacer()
        }
        // Rendered once per (image, filter) on a background queue, then cached.
        .task(id: editorImage?.id) {
            guard let editorImage else { thumbnail = nil; return }
            if let cached = ThumbnailCache.shared.cached(imageID: editorImage.id, filter: filter) {
                thumbnail = cached
                return
            }
            thumbnail = await ThumbnailCache.shared.thumbnail(
                imageID: editorImage.id, source: editorImage.thumbnail, filter: filter)
        }
    }
}

struct FilterView_Previews: PreviewProvider {
    static var previews: some View {
        HStack {
            FilterView(filter: CubeData(name: "kodak"), isSelected: false)
            FilterView(filter: CubeData(name: "green"), isSelected: true)
            FilterView(filter: CubeData(name: "summer"), isSelected: false)
        }
        .scenePadding()
    }
}
