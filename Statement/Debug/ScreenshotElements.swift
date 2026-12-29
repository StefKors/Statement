//
//  ScreenshotElements.swift
//  Statement
//
//  Draws single parts of the app on a transparent background for
//  Scripts/screenshots/make_elements.sh. Every part is the app's own view.
//  Nothing in this file exists in a Release build.
//

#if DEBUG
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

@MainActor
enum ScreenshotElements {
    static func export(to folder: URL) async {
        do {
            // The app draws its tiles from a small thumbnail. Cache large ones, so they stay sharp here.
            for name in tiles {
                _ = await ThumbnailCache.shared.thumbnail(imageID: photo.id, source: square(photo.preview), filter: CubeData(name: name))
            }
            edited = await Task.detached { Renderer.histogram(of: EditPipeline.apply(photo.preview, settings: EditSettings(filter: CubeData(name: "kodak")))) }.value
            original = await Task.detached { Renderer.histogram(of: photo.preview) }.value
            try await ElementExporter.export(elements, to: folder)
        } catch {
            fatalError("Could not export the elements: \(error)")
        }
    }

    /// A copy, because the window has already cached small thumbnails for its own picture.
    private nonisolated static let photo: EditorImage = {
        let photo = ScreenshotState.photo
        return EditorImage(ciImage: photo.ciImage, nsImage: photo.nsImage, data: photo.data, exif: photo.exif)
    }()
    private static let filters = ["greyscale", "summer", "infrared", "latte", "kodak"]
    private static let tiles = ["neutral", "kodak", "latte", "green", "summer", "infrared"]
    private static var original: Histogram?
    private static var edited: Histogram?

    private static var elements: [Element] {
        ["kodak", "summer", "infrared", "greyscale"].map { name in
            Element("photo-\(name)", pixels: 1200) { print(name) }
        }
        + ["kodak", "green", "infrared"].map { name in
            Element("filter-\(name)", pixels: 1200) { tile(name, isSelected: name == "kodak") }
        }
        + [
            Element("photos-fan", pixels: 1800) {
                ZStack {
                    ForEach(Array(filters.enumerated()), id: \.offset) { index, name in
                        let step = Double(index) - 2
                        print(name, width: 420)
                            .rotationEffect(.degrees(step * 9), anchor: UnitPoint(x: 0.5, y: 2.2))
                    }
                }
                .padding(.horizontal, 240)
                .padding(.vertical, 60)
            },
            Element("photos-stack", pixels: 1600) {
                ZStack {
                    print("greyscale").rotationEffect(.degrees(-7))
                    print("summer").rotationEffect(.degrees(4))
                    print("kodak").rotationEffect(.degrees(-1))
                }
                .padding(40)
            },
            Element("filter-tiles", pixels: 1600) {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(tiles.prefix(5), id: \.self) { tile($0, isSelected: $0 == "kodak") }
                }
                .padding(16)
                .modifier(Card())
            },
            Element("compare-stacked", pixels: 1440) {
                editor(.stacked) { StackedView { EditedImageView(ciImage: photo.preview) } }
                    .frame(width: 720, height: 480)
                    .modifier(PhotoShadow())
            },
            Element("compare-side-by-side", pixels: 1800) {
                editor(.sideBySide) { SideBySideView { EditedImageView(ciImage: photo.preview) } }
                    .frame(width: 900, height: 325)
                    .modifier(PhotoShadow())
            },
            Element("histogram-original", pixels: 1600) { histogram(original) },
            Element("histogram-kodak", pixels: 1600) { histogram(edited) },
            Element("photo-details", pixels: 1600) {
                VStack(alignment: .leading) { ExifDataView(exif: photo.exif) }
                    .padding(16)
                    .frame(width: 320, alignment: .leading)
                    .modifier(Card())
            },
            Element("paper-stack", pixels: 1400) { PaperStackView(hover: false).frame(width: 140, height: 160) },
            Element("compare-handle", pixels: 1200) { Resizer().frame(width: 40, height: 110) }
        ]
    }

    private static func editor(_ state: ScreenshotState, @ViewBuilder content: () -> some View) -> some View {
        content()
            .environmentObject(state.model())
            .environmentObject(state.inspector())
            .buttonStyle(.regularButtonStyle)
    }

    private static func print(_ filter: String, width: CGFloat = 480) -> some View {
        let inspector = InspectorModel()
        inspector.selectedFilter = CubeData(name: filter)
        return EditedImageView(ciImage: photo.preview)
            .environmentObject(inspector)
            .frame(width: width, height: width * 2 / 3)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .modifier(PhotoShadow())
            .environment(\.colorScheme, .light)
    }

    private static func tile(_ name: String, isSelected: Bool) -> some View {
        FilterView(filter: CubeData(name: name), isSelected: isSelected)
            .environment(\.editorImage, photo)
            .frame(width: 130)
            .padding(3)
    }

    private static func histogram(_ data: Histogram?) -> some View {
        HistogramView(data: data, channelOpacity: 0.8, blendMode: .normal)
            .frame(width: 400, height: 150)
    }

    private nonisolated static func square(_ image: CIImage) -> CIImage {
        let side = min(image.extent.width, image.extent.height)
        return image.cropped(to: CGRect(x: image.extent.midX - side / 2, y: image.extent.midY - side / 2, width: side, height: side))
    }

    private struct PhotoShadow: ViewModifier {
        func body(content: Content) -> some View {
            content.compositingGroup().shadow(color: .black.opacity(0.28), radius: 14, y: 6)
        }
    }

    /// The rounded box the inspector draws around its sections.
    private struct Card: ViewModifier {
        func body(content: Content) -> some View {
            content
                .background(.background, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay { RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.separator) }
                .compositingGroup()
                .shadow(color: .black.opacity(0.2), radius: 12, y: 5)
        }
    }
}

// MARK: - Exporter

/// One object to draw by itself on a transparent background.
struct Element {
    let name: String
    /// Longest side of the object in pixels. Shadows come on top of that.
    var pixels: CGFloat = 1600
    /// Room for shadows. The script trims what is left over. A tiny object needs a small one, or the
    /// drawing gets too large.
    var padding: CGFloat = 72
    /// Also save a PDF, for shapes that are pure vectors.
    var vector = false
    /// For views with a material, glass or an AppKit control, which only a window can draw. These are at the
    /// scale of the screen, so `pixels` does not apply.
    var inWindow = false
    let view: AnyView

    init(_ name: String, pixels: CGFloat = 1600, padding: CGFloat = 72, vector: Bool = false, inWindow: Bool = false, @ViewBuilder view: () -> some View) {
        self.name = name
        self.pixels = pixels
        self.padding = padding
        self.vector = vector
        self.inWindow = inWindow
        self.view = AnyView(view())
    }
}

@MainActor
enum ElementExporter {
    /// Writes every element in light and dark to `folder`, then a file called `done`.
    static func export(_ elements: [Element], to folder: URL) async throws {
        for scheme in [ColorScheme.light, .dark] {
            let target = folder.appending(path: scheme == .light ? "light" : "dark")
            try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
            for element in elements {
                if element.inWindow {
                    try await show(element, scheme: scheme, target: target.appending(path: "\(element.name).png"))
                    continue
                }
                let view = element.view.fixedSize().padding(element.padding)
                    .environment(\.colorScheme, scheme)
                let renderer = ImageRenderer(content: view)
                renderer.isOpaque = false
                // The first pass runs onAppear, the second one draws the result.
                _ = renderer.cgImage
                try await Task.sleep(for: .milliseconds(50))
                guard let size = renderer.cgImage.map({ CGSize(width: $0.width, height: $0.height) }) else {
                    throw CocoaError(.fileWriteUnknown, userInfo: [NSLocalizedDescriptionKey: "\(element.name) drew nothing"])
                }
                renderer.scale = element.pixels / (max(size.width, size.height) - 2 * element.padding)
                guard let image = renderer.cgImage.flatMap(sRGB) else {
                    throw CocoaError(.fileWriteUnknown, userInfo: [NSLocalizedDescriptionKey: "\(element.name) drew nothing"])
                }
                try write(image, to: target.appending(path: "\(element.name).png"))
                if element.vector {
                    writePDF(renderer, padding: element.padding, to: target.appending(path: "\(element.name).pdf"))
                }
            }
        }
        try Data().write(to: folder.appending(path: "done"))
    }

    /// Shows a view in a clear window of its own and waits for the script to capture it.
    private static func show(_ element: Element, scheme: ColorScheme, target: URL) async throws {
        let host = NSHostingView(rootView: element.view.fixedSize().padding(element.padding).ignoresSafeArea())
        host.frame.size = host.fittingSize
        let window = NSWindow(contentRect: CGRect(origin: .zero, size: host.fittingSize), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.contentView = host
        await ScreenshotWindow.showOnBackdrop(window)
        print("SCREENSHOT_ELEMENT \(window.windowNumber) \(target.path)")
        fflush(stdout)
        while !FileManager.default.fileExists(atPath: target.path) {
            try await Task.sleep(for: .milliseconds(50))
        }
        window.orderOut(nil)
    }

    /// SwiftUI may draw in another colour space. Every file is plain sRGB, so colours match everywhere.
    private static func sRGB(_ image: CGImage) -> CGImage? {
        guard let context = CGContext(
            data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return context.makeImage()
    }

    private static func write(_ image: CGImage, to url: URL) throws {
        guard let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
            throw CocoaError(.fileWriteUnknown)
        }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { throw CocoaError(.fileWriteUnknown) }
    }

    private static func writePDF(_ renderer: ImageRenderer<some View>, padding: CGFloat, to url: URL) {
        renderer.render { size, draw in
            // Without most of the padding, which is only there for shadows.
            var box = CGRect(x: 0, y: 0, width: size.width - 2 * padding + 8, height: size.height - 2 * padding + 8)
            guard let context = CGContext(url as CFURL, mediaBox: &box, nil) else { return }
            context.beginPDFPage(nil)
            context.translateBy(x: 4 - padding, y: 4 - padding)
            draw(context)
            context.endPDFPage()
            context.closePDF()
        }
    }
}
#endif
