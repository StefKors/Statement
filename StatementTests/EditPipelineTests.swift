import XCTest
@testable import Statement

final class EditPipelineTests: XCTestCase {
    private func settings(_ filter: String = "neutral", sepia: CGFloat = 0, vibrance: CGFloat = 0) -> EditSettings {
        EditSettings(sepia: sepia, vibrance: vibrance, filter: CubeData(name: filter))
    }

    func testNeutralPipelineKeepsColour() {
        let out = EditPipeline.apply(TestImages.solid(0.8, 0.4, 0.2), settings: settings())
        let p = TestImages.pixel(out)
        XCTAssertEqual(p.r, 204, accuracy: 6)
        XCTAssertEqual(p.g, 102, accuracy: 6)
        XCTAssertEqual(p.b, 51, accuracy: 6)
    }

    func testSepiaTintsTowardsWarm() {
        let out = EditPipeline.apply(TestImages.solid(0.5, 0.5, 0.5), settings: settings(sepia: 1))
        let p = TestImages.pixel(out)
        XCTAssertGreaterThan(p.r, p.b + 20)
    }

    func testZeroSepiaAndVibranceAreSkipped() {
        let input = TestImages.solid(0.3, 0.6, 0.9)
        var s = settings()
        s.filter = CubeData(name: "does_not_exist") // no cube -> pure passthrough
        let out = EditPipeline.apply(input, settings: s)
        XCTAssertEqual(out.extent, input.extent)
        XCTAssertEqual(TestImages.pixel(out).g, TestImages.pixel(input).g)
    }

    func testGreyscaleFilterDesaturates() {
        let out = EditPipeline.apply(TestImages.solid(1, 0, 0), settings: settings("greyscale"))
        let p = TestImages.pixel(out)
        XCTAssertEqual(p.r, p.g, accuracy: 12)
        XCTAssertEqual(p.g, p.b, accuracy: 12)
    }

    func testSettingsEquality() {
        XCTAssertEqual(settings(sepia: 0.5), settings(sepia: 0.5))
        XCTAssertNotEqual(settings(sepia: 0.5), settings(sepia: 0.6))
        XCTAssertNotEqual(settings("kodak"), settings("green"))
    }

    func testInspectorModelUsesPipeline() {
        let model = InspectorModel()
        model.sepiaToneIntensity = 1
        let p = TestImages.pixel(model.makeEditedImage(ciImage: TestImages.solid(0.5, 0.5, 0.5)))
        XCTAssertGreaterThan(p.r, p.b)
        XCTAssertEqual(model.settings.sepia, 1)
    }

    func testPipelinePerformanceOnPreviewSizedImage() throws {
        let image = Renderer.proxy(of: TestImages.solid(0.4, 0.5, 0.6, size: 1536, width: 2048), maxDimension: 2048)
        let s = settings("kodak", sepia: 0.3, vibrance: 0.4)
        measure { _ = Renderer.cgImage(from: EditPipeline.apply(image, settings: s)) }
    }
}
