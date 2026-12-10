//
//  Model.swift
//  Statement
//
//  Created by Stef Kors on 08/05/2023.
//


import SwiftUI
import AppKit
import PhotosUI
import CoreTransferable


enum ViewType: String, CaseIterable, Identifiable {
    case stacked
    case sideBySide
    var id: Self { self }
}

@MainActor
class Model: ObservableObject {
    private let store: ImageStore

    /// - Parameter restore: reload the last opened image in the background.
    init(store: ImageStore = .standard, restore: Bool = true) {
        self.store = store
        if restore {
            Task { await restoreLastImage() }
        }
    }

    @Published private(set) var imageState: ImageState = .empty
    @Published var imageSelection: PhotosPickerItem? = nil {
        didSet {
            withAnimation(.easeIn(duration: 0.15)) {
                if let imageSelection {
                    let progress = loadTransferable(from: imageSelection)
                    imageState = .loading(progress)
                } else {
                    clearImage()
                }
            }
        }
    }
    @AppStorage("viewPreference") var viewPreference: ViewType = .stacked

    func setImage(_ image: EditorImage) {
        imageState = .success(image)
        let store = store
        let data = image.data
        Task.detached(priority: .utility) { try? store.save(data) }
    }

    func clearImage() {
        imageState = .empty
        store.clear()
    }

    /// Decode on a background task so launch doesn't block on a large image.
    func restoreLastImage() async {
        let store = store
        let restored = await Task.detached(priority: .userInitiated) { () -> EditorImage? in
            store.migrateLegacyIfNeeded()
            guard let data = store.load() else { return nil }
            guard let image = try? EditorImage(data: data) else {
                store.clear() // corrupt file: don't retry it on every launch
                return nil
            }
            return image
        }.value
        if case .empty = imageState, let restored {
            imageState = .success(restored)
        }
    }

    private func loadTransferable(from imageSelection: PhotosPickerItem) -> Progress {
        return imageSelection.loadTransferable(type: EditorImage.self) { result in
            DispatchQueue.main.async {
                guard imageSelection == self.imageSelection else {
                    return
                }
                withAnimation(.easeIn(duration: 0.15)) {
                    switch result {
                    case .success(let editorImage?):
                        self.setImage(editorImage)
                    case .success(nil):
                        self.imageState = .empty
                    case .failure(let error):
                        self.imageState = .failure(error)
                    }
                }
            }
        }
    }
}
