import XCTest
@testable import Statement

final class FilterLibraryTests: XCTestCase {
    func testFilterNamesAreUnique() {
        XCTAssertEqual(Set(FilterLibrary.names).count, FilterLibrary.names.count)
        XCTAssertEqual(FilterLibrary.all.count, 108)
    }

    func testDisplayNameFormatting() {
        XCTAssertEqual(CubeData(name: "infrared_alt").name, "Infrared alt")
        XCTAssertEqual(CubeData(name: "Canon Cinema 1").name, "Canon Cinema 1")
    }

    func testEveryLUTAssetLoadsWithExpectedSize() throws {
        let floats = 64 * 64 * 64 * 4
        for cube in FilterLibrary.all {
            let data = try CubeData.loadCubeData(name: cube.id, dimension: cube.dimension)
            XCTAssertEqual(data.count, floats * MemoryLayout<Float>.size, cube.id)
        }
    }

    func testCubeValuesAreNormalised() throws {
        let data = try CubeData.loadCubeData(name: "kodak", dimension: 64)
        let values = data.withUnsafeBytes { Array($0.bindMemory(to: Float.self)) }
        XCTAssertGreaterThanOrEqual(values.min()!, 0)
        XCTAssertLessThanOrEqual(values.max()!, 1)
        XCTAssertGreaterThan(values.max()!, 0.9)
    }

    func testNeutralLUTIsNearIdentity() throws {
        let d = 64
        let data = try CubeData.loadCubeData(name: "neutral", dimension: d)
        let values = data.withUnsafeBytes { Array($0.bindMemory(to: Float.self)) }
        // CIColorCube layout: red varies fastest, then green, then blue.
        for (r, g, b) in [(0, 0, 0), (63, 0, 0), (0, 63, 0), (0, 0, 63), (63, 63, 63), (32, 10, 50)] {
            let i = ((b * d + g) * d + r) * 4
            XCTAssertEqual(values[i], Float(r) / 63, accuracy: 0.02)
            XCTAssertEqual(values[i + 1], Float(g) / 63, accuracy: 0.02)
            XCTAssertEqual(values[i + 2], Float(b) / 63, accuracy: 0.02)
        }
    }

    func testWrongSizeThrows() throws {
        let cg = Renderer.cgImage(from: TestImages.solid(0, 0, 0, size: 10))!
        XCTAssertThrowsError(try CubeData.createColorCubeData(inputImage: cg, cubeDimension: 64)) {
            XCTAssertEqual($0 as? ColorCubeHelperError, .incorrectImageSize)
        }
    }

    func testMissingAssetReturnsNilInsteadOfCrashing() {
        let cache = CubeCache(countLimit: 2)
        XCTAssertNil(cache.data(for: CubeData(name: "does_not_exist")))
        XCTAssertEqual(cache.loadCount, 0)
    }

    func testCacheDecodesOnlyOnce() {
        let cache = CubeCache(countLimit: 2)
        let cube = CubeData(name: "kodak")
        XCTAssertNotNil(cache.data(for: cube))
        XCTAssertNotNil(cache.data(for: cube))
        XCTAssertEqual(cache.loadCount, 1)
    }

    func testCacheEvictsBeyondLimit() {
        let cache = CubeCache(countLimit: 1)
        _ = cache.data(for: CubeData(name: "kodak"))
        _ = cache.data(for: CubeData(name: "green"))
        _ = cache.data(for: CubeData(name: "kodak"))
        XCTAssertGreaterThanOrEqual(cache.loadCount, 2)
    }

    func testCubeEqualityIsByIdentityNotBytes() {
        XCTAssertEqual(CubeData(name: "kodak"), CubeData(name: "kodak"))
        XCTAssertNotEqual(CubeData(name: "kodak"), CubeData(name: "green"))
    }

    func testCreatingInspectorModelDoesNotDecodeLUTs() {
        let before = CubeCache.shared.loadCount
        let start = Date()
        let model = InspectorModel()
        XCTAssertEqual(CubeCache.shared.loadCount, before)
        XCTAssertEqual(model.filters.count, FilterLibrary.all.count)
        XCTAssertLessThan(Date().timeIntervalSince(start), 0.05)
    }
}
