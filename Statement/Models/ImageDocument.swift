//
//  ImageDocument.swift
//  Statement
//
//  Created by Stef Kors on 10/05/2023.
//

import SwiftUI
import UniformTypeIdentifiers

/// Holds already-encoded image bytes, so presenting the exporter does no rendering work.
struct ImageDocument: FileDocument {
    static var readableContentTypes: [UTType] { Renderer.exportTypes }
    static var writableContentTypes: [UTType] { Renderer.exportTypes }

    var data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        self.data = data
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
