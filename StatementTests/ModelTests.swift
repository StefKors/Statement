import XCTest
@testable import Statement

@MainActor
final class ModelTests: XCTestCase {
    var dir: URL!
    var store: ImageStore!

    override func setUp() {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("StatementTests-\(UUID().uuidString)")
        store = ImageStore(directory: dir)
    }

    override func tearDown() { try? FileManager.default.removeItem(at: dir) }

    private func makeImage(width: Int = 3000) throws -> EditorImage {
        try EditorImage(data: TestImages.pngData(TestImages.solid(0.3, 0.6, 0.9, size: width / 2, width: width)))
    }

    func testEditorImageBuildsProxies() throws {
        let image = try makeImage()
        XCTAssertEqual(image.ciImage.extent.width, 3000)
        XCTAssertEqual(image.preview.extent.width, EditorImage.previewDimension, accuracy: 2)
        XCTAssertEqual(image.thumbnail.extent.width, EditorImage.thumbnailDimension, accuracy: 2)
    }

    func testInvalidDataThrows() {
        XCTAssertThrowsError(try EditorImage(data: Data([1, 2, 3])))
    }

    func testSetImagePersistsAndClearRemoves() async throws {
        let model = Model(store: store, restore: false)
        let image = try makeImage(width: 100)
        model.setImage(image)
        XCTAssertNotNil(model.imageState.image)
        try await waitUntil { self.store.load() == image.data }

        model.clearImage()
        XCTAssertNil(model.imageState.image)
        XCTAssertNil(store.load(), "cleared image must not come back on next launch")
    }

    func testRestoresLastImageOnInit() async throws {
        let image = try makeImage(width: 100)
        try store.save(image.data)
        let model = Model(store: store, restore: true)
        try await waitUntil { model.imageState.image != nil }
        XCTAssertEqual(model.imageState.image?.data, image.data)
    }

    func testCorruptStoredImageIsDiscarded() async throws {
        try store.save(Data([0, 1, 2, 3]))
        let model = Model(store: store, restore: false)
        await model.restoreLastImage()
        XCTAssertNil(model.imageState.image)
        XCTAssertNil(store.load())
    }

    func testRestoreDoesNotClobberNewerImage() async throws {
        try store.save(try makeImage(width: 100).data)
        let model = Model(store: store, restore: false)
        let fresh = try makeImage(width: 200)
        model.setImage(fresh)
        await model.restoreLastImage()
        XCTAssertEqual(model.imageState.image?.id, fresh.id)
    }

    func testLaunchWithoutImageIsCheap() {
        let start = Date()
        _ = Model(store: store, restore: true)
        _ = InspectorModel()
        XCTAssertLessThan(Date().timeIntervalSince(start), 0.1)
    }

    private func waitUntil(timeout: TimeInterval = 5, _ condition: @escaping () -> Bool) async throws {
        let deadline = Date().addingTimeInterval(timeout)
        while !condition() {
            if Date() > deadline { XCTFail("timed out"); return }
            try await Task.sleep(for: .milliseconds(20))
        }
    }
}
