//
//  EditorImage.swift
//  Statement
//
//  Created by Stef Kors on 09/05/2023.
//

import SwiftUI

enum TransferError: Error {
    case importFailed
}

struct EditorImage: Transferable, Identifiable {
    /// Full resolution image (used for export).
    let ciImage: CIImage
    /// Bitmap-backed proxy (max 2048 px) used for on-screen editing and histograms.
    let preview: CIImage
    /// Tiny bitmap-backed proxy used for the filter list.
    let thumbnail: CIImage
    let nsImage: NSImage
    let data: Data
    let exif: Exif
    let id: UUID = UUID()

    var image: Image { Image(nsImage: nsImage) }

    static let previewDimension: CGFloat = 2048
    static let thumbnailDimension: CGFloat = 100

    init(ciImage: CIImage, nsImage: NSImage, data: Data, exif: Exif) {
        self.ciImage = ciImage
        self.nsImage = nsImage
        self.data = data
        self.exif = exif
        self.preview = Renderer.proxy(of: ciImage, maxDimension: Self.previewDimension)
        self.thumbnail = Renderer.proxy(of: ciImage, maxDimension: Self.thumbnailDimension)
    }

    /// Decodes once. Safe to call off the main thread.
    init(data: Data) throws {
        guard let nsImage = NSImage(data: data),
              let ciImage = CIImage(data: data, options: [.applyOrientationProperty: true]) else {
            throw TransferError.importFailed
        }
        self.init(ciImage: ciImage, nsImage: nsImage, data: data, exif: Exif(data: data))
    }

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(importedContentType: .image) { data in
            try EditorImage(data: data)
        }
    }
}

extension EditorImage: @unchecked Sendable {}

extension EditorImage {
    static let preview: EditorImage = .init(
        ciImage: CIImage(color: .blue).cropped(to: CGRect(x: 0, y: 0, width: 64, height: 64)),
        nsImage: NSImage(),
        data: Data(),
        exif: Exif()
    )
}
