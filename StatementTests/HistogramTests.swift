import XCTest
@testable import Statement

final class HistogramTests: XCTestCase {
    func testSolidRedConcentratesInExpectedBins() throws {
        let cg = try XCTUnwrap(Renderer.cgImage(from: TestImages.solid(1, 0, 0, size: 20)))
        let h = try XCTUnwrap(cg.histogram())
        XCTAssertEqual(h.red.count, 256)
        XCTAssertEqual(h.red[255], 400)
        XCTAssertEqual(h.green[0], 400)
        XCTAssertEqual(h.blue[0], 400)
        XCTAssertEqual(h.red.reduce(0, +), 400)
    }

    func testHistogramOfCIImageDownscalesLargeImages() throws {
        let h = try XCTUnwrap(Renderer.histogram(of: TestImages.solid(0, 1, 0, size: 2000), maxDimension: 100))
        XCTAssertEqual(h.green.reduce(0, +), 100 * 100, accuracy: 100 * 2) // lanczos edge rounding
        XCTAssertGreaterThan(h.green[255], 9000)
    }

    func testEmptyExtentReturnsNilInsteadOfCrashing() {
        XCTAssertNil(Renderer.histogram(of: CIImage.empty()))
    }
}
