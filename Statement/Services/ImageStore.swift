//
//  ImageStore.swift
//  Statement
//
//  Persists the last opened image as a file in Application Support
//  (it used to live in UserDefaults, which is meant for small values).
//

import Foundation

struct ImageStore: Sendable {
    static let legacyDefaultsKey = "imageDataStorage"

    let directory: URL
    var fileURL: URL { directory.appendingPathComponent("last-image") }

    static var standard: ImageStore {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return ImageStore(directory: base.appendingPathComponent("Statement", isDirectory: true))
    }

    func save(_ data: Data) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try data.write(to: fileURL, options: .atomic)
    }

    func load() -> Data? { try? Data(contentsOf: fileURL) }

    func clear() { try? FileManager.default.removeItem(at: fileURL) }

    /// Moves an image stored by older versions in UserDefaults into the file store.
    func migrateLegacyIfNeeded(defaults: UserDefaults = .standard) {
        guard let legacy = defaults.data(forKey: Self.legacyDefaultsKey) else { return }
        if load() == nil { try? save(legacy) }
        defaults.removeObject(forKey: Self.legacyDefaultsKey)
    }
}
