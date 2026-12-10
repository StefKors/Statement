import XCTest
import UniformTypeIdentifiers
@testable import Statement

final class RendererTests: XCTestCase {
    func testDownscaleKeepsAspectAndNeverUpscales() {
        let big = TestImages.solid(0.5, 0.5, 0.5, size: 1000, width: 2000)
        let small = Renderer.downscaled(big, maxDimension: 500)
        XCTAssertEqual(small.extent.width, 500, accuracy: 2)
        XCTAssertEqual(small.extent.height, 250, accuracy: 2)

        let tiny = TestImages.solid(0, 0, 0, size: 10)
        XCTAssertEqual(Renderer.downscaled(tiny, maxDimension: 500).extent, tiny.extent)
    }

    func testProxyIsBitmapBackedAndSmall() {
        let proxy = Renderer.proxy(of: TestImages.solid(1, 0, 0, size: 800, width: 1600), maxDimension: 400)
        XCTAssertEqual(max(proxy.extent.width, proxy.extent.height), 400, accuracy: 2)
        XCTAssertNotNil(proxy.cgImage, "proxy should wrap a real CGImage so it is not re-decoded each frame")
    }

    func testEncodeProducesDecodableFilesOfEachType() throws {
        let image = TestImages.solid(0.2, 0.5, 0.8, size: 48, width: 64)
        // TIFF may be little ("II") or big ("MM") endian.
        let magic: [UTType: [[UInt8]]] = [.png: [[0x89, 0x50, 0x4E, 0x47]], .jpeg: [[0xFF, 0xD8]], .tiff: [[0x49, 0x49], [0x4D, 0x4D]]]
        for type in [UTType.png, .jpeg, .tiff] {
            let data = try Renderer.encode(image, as: type)
            XCTAssertTrue(magic[type]!.contains { Array(data.prefix($0.count)) == $0 }, type.identifier)
            let decoded = try XCTUnwrap(CIImage(data: data), type.identifier)
            XCTAssertEqual(decoded.extent.size, CGSize(width: 64, height: 48), type.identifier)
        }
    }

    func testHEICEncodes() throws {
        do {
            let data = try Renderer.encode(TestImages.solid(0.2, 0.5, 0.8, size: 64), as: .heic)
            XCTAssertNotNil(CIImage(data: data))
        } catch ExportError.encodingFailed {
            throw XCTSkip("HEIC encoder unavailable on this machine")
        }
    }

    func testJPEGQualityAffectsSize() throws {
        // noisy image so quality matters
        let noise = CIFilter(name: "CIRandomGenerator")!.outputImage!.cropped(to: CGRect(x: 0, y: 0, width: 256, height: 256))
        let low = try Renderer.encode(noise, as: .jpeg, quality: 0.1)
        let high = try Renderer.encode(noise, as: .jpeg, quality: 1.0)
        XCTAssertLessThan(low.count, high.count)
    }

    func testUnsupportedTypeThrows() {
        XCTAssertThrowsError(try Renderer.encode(TestImages.solid(0, 0, 0), as: .gif)) {
            XCTAssertEqual($0 as? ExportError, .unsupportedType(UTType.gif.identifier))
        }
    }

    func testExportAppliesEdits() throws {
        let settings = EditSettings(sepia: 1, vibrance: 0, filter: CubeData(name: "neutral"))
        let data = try Renderer.export(TestImages.solid(0.5, 0.5, 0.5), settings: settings, as: .png)
        let p = TestImages.pixel(try XCTUnwrap(CIImage(data: data)))
        XCTAssertGreaterThan(p.r, p.b + 20)
    }

    func testImageDocumentKeepsBytes() {
        let bytes = Data([1, 2, 3])
        XCTAssertEqual(ImageDocument(data: bytes).data, bytes)
        XCTAssertTrue(ImageDocument.writableContentTypes.contains(.png))
    }

    func testThumbnailRenderAndCache() async throws {
        let id = UUID()
        let cache = ThumbnailCache(countLimit: 10)
        let source = TestImages.solid(0.5, 0.5, 0.5, size: 40)
        let filter = CubeData(name: "kodak")
        XCTAssertNil(cache.cached(imageID: id, filter: filter))
        let first = await cache.thumbnail(imageID: id, source: source, filter: filter)
        XCTAssertNotNil(first)
        XCTAssertTrue(cache.cached(imageID: id, filter: filter) === first)
    }
}
