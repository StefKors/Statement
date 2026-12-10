//
//  FilterLibrary.swift
//  Statement
//
//  LUT filters. The list is just names; the 4 MB float cube for each filter is
//  decoded lazily on first use and kept in a small LRU cache.
//

import SwiftUI
import Accelerate
import os

enum ColorCubeHelperError: Error, Equatable {
    case incorrectImageSize
    case unableToCreateDataProvider
    case unableToGetBitmpaDataBuffer
    case assetNotFound(String)
}

private final class BundleToken {}

extension StringProtocol {
    var firstUppercased: String { prefix(1).uppercased() + dropFirst() }
    var firstCapitalized: String { prefix(1).capitalized + dropFirst() }
}

struct CubeData: Identifiable, Equatable, Hashable, Sendable {
    let id: String
    let name: String
    let dimension: Int
    let extrapolate: Bool = true

    init(name: String, dimension: Int = 64) {
        self.id = name
        self.name = name.replacingOccurrences(of: "_", with: " ").firstUppercased
        self.dimension = dimension
    }

    static func == (lhs: CubeData, rhs: CubeData) -> Bool { lhs.id == rhs.id && lhs.dimension == rhs.dimension }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }

    var colorSpace: CGColorSpace { CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB() }

    /// Float RGBA cube data, or `nil` if the asset is missing/invalid. Cached.
    var data: Data? { CubeCache.shared.data(for: self) }

    /// Decodes the LUT image asset into a float cube. Throws instead of crashing.
    static func loadCubeData(name: String, dimension: Int) throws -> Data {
        guard let image = Bundle(for: BundleToken.self).image(forResource: name),
              let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            throw ColorCubeHelperError.assetNotFound(name)
        }
        return try createColorCubeData(inputImage: cgImage, cubeDimension: dimension)
    }

    static func createColorCubeData(inputImage cgImage: CGImage, cubeDimension: Int) throws -> Data {
        let pixels = cgImage.width * cgImage.height
        let channels = 4

        // If the number of pixels doesn't match what's needed for the supplied cube dimension, abort.
        guard pixels == cubeDimension * cubeDimension * cubeDimension else {
            throw ColorCubeHelperError.incorrectImageSize
        }
        guard cgImage.bitsPerComponent == 8, cgImage.bitsPerPixel == 32, cgImage.bytesPerRow == cgImage.width * 4,
              let provider = cgImage.dataProvider, let bitmap = provider.data,
              let inBuffer = CFDataGetBytePtr(bitmap), CFDataGetLength(bitmap) >= pixels * channels else {
            throw ColorCubeHelperError.unableToGetBitmpaDataBuffer
        }

        let count = pixels * channels
        var cube = Data(count: count * MemoryLayout<Float>.size)
        cube.withUnsafeMutableBytes { raw in
            let out = raw.bindMemory(to: Float.self).baseAddress!
            // uint8 -> float, then scale into 0...1.
            vDSP_vfltu8(inBuffer, 1, out, 1, UInt(count))
            var divisor = Float(255.0)
            vDSP_vsdiv(out, 1, &divisor, out, 1, UInt(count))
        }
        return cube
    }
}

/// Thread-safe LRU of decoded cubes (each ~4 MB).
final class CubeCache: @unchecked Sendable {
    static let shared = CubeCache(countLimit: 6)

    private let cache = NSCache<NSString, NSData>()
    private let lock = NSLock()
    private var _loadCount = 0
    private let log = Logger(subsystem: "com.stefkors.Statement", category: "CubeCache")

    init(countLimit: Int) { cache.countLimit = countLimit }

    /// Number of times a cube was actually decoded from disk (for tests/diagnostics).
    var loadCount: Int { lock.lock(); defer { lock.unlock() }; return _loadCount }

    func data(for cube: CubeData) -> Data? {
        if let hit = cache.object(forKey: cube.id as NSString) { return hit as Data }
        do {
            let data = try CubeData.loadCubeData(name: cube.id, dimension: cube.dimension)
            lock.lock(); _loadCount += 1; lock.unlock()
            cache.setObject(data as NSData, forKey: cube.id as NSString)
            return data
        } catch {
            log.error("Failed to load LUT \(cube.id, privacy: .public): \(String(describing: error), privacy: .public)")
            return nil
        }
    }
}

enum FilterLibrary {
    // converted wrong luts with: https://www.color.io/free-online-lut-converter
    static let names: [String] = [
        "neutral",
        "kodak",
        "latte",
        "green",
        "summer",
        "americano",
        "gloss",
        "contrast",
        "bright",
        "spring",
        "dew",
        "basic",
        "infrared",
        "infrared_alt",
        "greyscale",
        "yellow",
        "agfa_advantix_100",
        "agfa_advantix_200",
        "agfa_advantix_400",
        "agfa_agfachrome_ct_precisa_100",
        "agfa_agfachrome_ct_precisa_200",
        "agfa_agfachrome_rsx2_050",
        "agfa_agfachrome_rsx2_100",
        "agfa_agfachrome_rsx2_200",
        "agfa_agfacolor_futura_100_plus",
        "agfa_agfacolor_futura_200_plus",
        "agfa_agfacolor_futura_400_plus",
        "agfa_agfacolor_futura_ii_100_plus",
        "agfa_agfacolor_futura_ii_200_plus",
        "agfa_agfacolor_futura_ii_400_plus",
        "agfa_agfacolor_hdc_100_plus",
        "agfa_agfacolor_hdc_200_plus",
        "agfa_agfacolor_hdc_400_plus",
        "agfa_agfacolor_optima_ii_100",
        "agfa_agfacolor_optima_ii_200",
        "agfa_agfacolor_vista_050",
        "agfa_agfacolor_vista_100",
        "agfa_agfacolor_vista_200",
        "agfa_agfacolor_vista_400",
        "agfa_agfacolor_vista_800",
        "eastman_double_x_neg_12_min",
        "eastman_double_x_neg_4_min",
        "eastman_double_x_neg_5_min",
        "eastman_double_x_neg_6_min",
        "fujifilm_f_125",
        "fujifilm_f_250",
        "fujifilm_f_400",
        "fujifilm_fci",
        "fujifilm_fp2900z",
        "kodak_dscs_3151",
        "kodak_dscs_3152",
        "kodak_dscs_3153",
        "kodak_dscs_3154",
        "kodak_dscs_3155",
        "kodak_dscs_3156",
        "kodak_ektachrome_100",
        "kodak_ektachrome_100_plus",
        "kodak_ektachrome_320t",
        "kodak_ektachrome_400x",
        "kodak_ektachrome_64",
        "kodak_ektachrome_64t",
        "kodak_ektachrome_e100s",
        "kodak_gold_100",
        "kodak_gold_200",
        "kodak_kaf_2001",
        "kodak_kaf_3000",
        "kodak_kai_0311",
        "kodak_kai_0372",
        "kodak_kai_1010",
        "kodak_kodachrome_200",
        "kodak_kodachrome_25",
        "kodak_kodachrome_64",
        "kodak_max_zoom_800",
        "kodak_optura_981111",
        "kodak_optura_981111_slrr",
        "kodak_optura_981113",
        "kodak_optura_981114",
        "kodak_porta_400nc",
        "kodak_porta_400vc",
        "kodak_porta_800",
        "kodak_portra_100t",
        "kodak_portra_160nc",
        "kodak_portra_160vc",
        "Canon Cinema 1",
        "Canon Cinema 2",
        "Canon Cinema 3",
        "Canon Cinema 4",
        "Canon Cinema 5",
        "Canon Cinema 6",
        "Canon Cinema 7",
        "Canon Cinema 8",
        "Canon Cinema 9",
        "Canon Cinema 10",
        "Canon Cinema 11",
        "Canon Cinema 12",
        "Canon Cinema 13",
        "Canon Cinema 14",
        "Canon Cinema 15",
        "Canon Cinema 16",
        "Canon Cinema 17",
        "Canon Cinema 18",
        "Canon Cinema 19",
        "Canon Cinema 20",
        "Canon Cinema 21",
        "Canon Cinema 22",
        "Canon Cinema 23",
        "Canon Cinema 24",
        "Canon Cinema 25",
    ]

    static let all: [CubeData] = names.map { CubeData(name: $0) }
}
