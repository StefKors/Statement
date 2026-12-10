//
//  EditPipeline.swift
//  Statement
//
//  Pure image-processing helpers: the edit chain, a shared CIContext,
//  downscaling, histogram + thumbnail rendering and export encoding.
//

import SwiftUI
import CoreImage
import UniformTypeIdentifiers
import SwiftUICoreImage

struct EditSettings: Equatable {
    var sepia: CGFloat = 0
    var vibrance: CGFloat = 0
    var filter: CubeData
}

enum EditPipeline {
    static func apply(_ image: CIImage, settings: EditSettings) -> CIImage {
        var output = image
        if settings.sepia > 0 {
            output = output.sepiaTone(intensity: Float(settings.sepia))
        }
        if settings.vibrance != 0 {
            output = output.vibrance(amount: Float(settings.vibrance))
        }
        if let cube = settings.filter.data {
            output = output.colorCubeWithColorSpace(
                cubeDimension: settings.filter.dimension,
                cubeData: cube,
                extrapolate: settings.filter.extrapolate,
                colorSpace: settings.filter.colorSpace
            )
        }
        return output
    }
}

struct Histogram: Equatable, Sendable {
    var red: [UInt]
    var green: [UInt]
    var blue: [UInt]
}

enum ExportError: Error, Equatable {
    case unsupportedType(String)
    case encodingFailed
}

enum Renderer {
    /// One context for the whole app: contexts are expensive and own the GPU caches.
    static let context = CIContext()

    static let srgb = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()

    /// Lazily downscales so the longest side is at most `maxDimension` (never upscales).
    static func downscaled(_ image: CIImage, maxDimension: CGFloat) -> CIImage {
        let extent = image.extent
        guard extent.width.isFinite, extent.height.isFinite else { return image }
        let longest = max(extent.width, extent.height)
        guard longest > maxDimension, longest > 0 else { return image }
        let scale = maxDimension / longest
        return image
            .applyingFilter("CILanczosScaleTransform", parameters: [
                kCIInputScaleKey: scale,
                kCIInputAspectRatioKey: 1.0,
            ])
    }

    static func cgImage(from image: CIImage) -> CGImage? {
        let extent = image.extent
        guard !extent.isEmpty, extent.width.isFinite, extent.height.isFinite else { return nil }
        return context.createCGImage(image, from: extent, format: .RGBA8, colorSpace: image.colorSpace ?? srgb)
    }

    /// A downscaled *bitmap-backed* copy: re-renders are then cheap because the
    /// source JPEG/HEIC is no longer decoded on every frame.
    static func proxy(of image: CIImage, maxDimension: CGFloat) -> CIImage {
        let small = downscaled(image, maxDimension: maxDimension)
        guard let cg = cgImage(from: small) else { return small }
        return CIImage(cgImage: cg)
    }

    static func histogram(of image: CIImage, maxDimension: CGFloat = 512) -> Histogram? {
        guard let cg = cgImage(from: downscaled(image, maxDimension: maxDimension)) else { return nil }
        return cg.histogram()
    }

    static func thumbnail(of image: CIImage, settings filter: CubeData) -> NSImage? {
        var output = image
        if let cube = filter.data {
            output = output.colorCubeWithColorSpace(
                cubeDimension: filter.dimension,
                cubeData: cube,
                extrapolate: filter.extrapolate,
                colorSpace: filter.colorSpace
            )
        }
        guard let cg = cgImage(from: output) else { return nil }
        return NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
    }

    static let exportTypes: [UTType] = [.png, .jpeg, .tiff, .heic]

    static func encode(_ image: CIImage, as type: UTType, quality: Double = 0.9) throws -> Data {
        let colorSpace = image.colorSpace ?? srgb
        let options: [CIImageRepresentationOption: Any] = [
            CIImageRepresentationOption(rawValue: kCGImageDestinationLossyCompressionQuality as String): quality,
        ]
        let data: Data?
        switch type {
        case .png: data = context.pngRepresentation(of: image, format: .RGBA8, colorSpace: colorSpace)
        case .jpeg: data = context.jpegRepresentation(of: image, colorSpace: colorSpace, options: options)
        case .tiff: data = context.tiffRepresentation(of: image, format: .RGBA8, colorSpace: colorSpace)
        case .heic: data = context.heifRepresentation(of: image, format: .RGBA8, colorSpace: colorSpace, options: options)
        default: throw ExportError.unsupportedType(type.identifier)
        }
        guard let data, !data.isEmpty else { throw ExportError.encodingFailed }
        return data
    }

    /// Full-resolution render of the edited image, encoded for export.
    static func export(_ image: CIImage, settings: EditSettings, as type: UTType, quality: Double = 0.9) throws -> Data {
        try encode(EditPipeline.apply(image, settings: settings), as: type, quality: quality)
    }
}

/// Caches filter thumbnails per (image, filter) and renders them off the main thread.
final class ThumbnailCache: @unchecked Sendable {
    static let shared = ThumbnailCache(countLimit: 400)
    private let cache = NSCache<NSString, NSImage>()
    init(countLimit: Int) { cache.countLimit = countLimit }

    func cached(imageID: UUID, filter: CubeData) -> NSImage? {
        cache.object(forKey: key(imageID, filter))
    }

    func thumbnail(imageID: UUID, source: CIImage, filter: CubeData) async -> NSImage? {
        let key = key(imageID, filter)
        if let hit = cache.object(forKey: key) { return hit }
        let rendered = await Task.detached(priority: .utility) {
            UncheckedImage(value: Renderer.thumbnail(of: source, settings: filter))
        }.value.value
        if let rendered { cache.setObject(rendered, forKey: key) }
        return rendered
    }

    private func key(_ id: UUID, _ filter: CubeData) -> NSString { "\(id.uuidString)-\(filter.id)" as NSString }
}

/// NSImage is only `Sendable` from macOS 14; our images are never mutated after creation.
private struct UncheckedImage: @unchecked Sendable { let value: NSImage? }
