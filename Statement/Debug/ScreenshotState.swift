//
//  ScreenshotState.swift
//  Statement
//
//  Seeds a named app state for Scripts/screenshots/make_screenshots.sh.
//  Nothing in this file exists in a Release build, and nothing changes in a
//  Debug build unless STATEMENT_SCREENSHOT_STATE is set.
//

#if DEBUG
import SwiftUI

enum ScreenshotState: String, CaseIterable {
    case empty
    case stacked
    case sideBySide = "side-by-side"
    case filter

    private static let environment = ProcessInfo.processInfo.environment

    static let current: ScreenshotState? = {
        guard let name = environment["STATEMENT_SCREENSHOT_STATE"], !name.isEmpty else { return nil }
        guard let state = ScreenshotState(rawValue: name) else {
            fatalError("Unknown STATEMENT_SCREENSHOT_STATE '\(name)'")
        }
        return state
    }()

    static let elementsFolder = environment["STATEMENT_ELEMENTS"].map { URL(filePath: $0) }

    /// The sample picture from Scripts/screenshots. It is not part of the app.
    static let photo: EditorImage = {
        guard let path = environment["STATEMENT_SCREENSHOT_PHOTO"],
              let data = FileManager.default.contents(atPath: path),
              let image = try? EditorImage(data: data) else {
            fatalError("STATEMENT_SCREENSHOT_PHOTO must be the path of a picture")
        }
        return image
    }()

    var filterName: String {
        switch self {
        case .empty: "neutral"
        case .stacked: "kodak"
        case .sideBySide: "summer"
        case .filter: "infrared"
        }
    }

    var viewType: ViewType { self == .sideBySide ? .sideBySide : .stacked }

    /// A model that never touches the saved picture.
    @MainActor func model() -> Model {
        // Laid over the saved setting, not stored.
        UserDefaults.standard.setVolatileDomain(
            UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain).merging(["viewPreference": viewType.rawValue]) { $1 },
            forName: UserDefaults.argumentDomain
        )
        let folder = FileManager.default.temporaryDirectory.appending(path: "statement-screenshots")
        let model = Model(store: ImageStore(directory: folder), restore: false)
        if self != .empty { model.setImage(Self.photo) }
        return model
    }

    func inspector() -> InspectorModel {
        let inspector = InspectorModel()
        inspector.selectedFilter = CubeData(name: filterName)
        if self == .stacked { inspector.vibranceAmount = 0.4 }
        if self == .sideBySide { inspector.sepiaToneIntensity = 0.15 }
        return inspector
    }

    /// Shows the window for the script, or draws the single elements instead when it asked for those.
    @MainActor static func present() async {
        guard current != nil else { return }
        if let elementsFolder {
            await ScreenshotElements.export(to: elementsFolder)
        } else {
            await ScreenshotWindow.present(size: CGSize(width: 1200, height: 860))
        }
    }
}
#endif
