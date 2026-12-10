import XCTest
@testable import Statement

final class ImageStoreTests: XCTestCase {
    var dir: URL!
    var store: ImageStore!

    override func setUp() {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("StatementTests-\(UUID().uuidString)")
        store = ImageStore(directory: dir)
    }

    override func tearDown() { try? FileManager.default.removeItem(at: dir) }

    func testSaveLoadClear() throws {
        XCTAssertNil(store.load())
        try store.save(Data([1, 2, 3]))
        XCTAssertEqual(store.load(), Data([1, 2, 3]))
        try store.save(Data([9]))
        XCTAssertEqual(store.load(), Data([9]), "save overwrites")
        store.clear()
        XCTAssertNil(store.load())
        store.clear() // clearing twice is fine
    }

    func testMigratesLegacyUserDefaultsData() throws {
        let defaults = UserDefaults(suiteName: "StatementTests-\(UUID().uuidString)")!
        defaults.set(Data([7, 7]), forKey: ImageStore.legacyDefaultsKey)
        store.migrateLegacyIfNeeded(defaults: defaults)
        XCTAssertEqual(store.load(), Data([7, 7]))
        XCTAssertNil(defaults.data(forKey: ImageStore.legacyDefaultsKey))
    }

    func testMigrationDoesNotOverwriteNewerFile() throws {
        let defaults = UserDefaults(suiteName: "StatementTests-\(UUID().uuidString)")!
        try store.save(Data([1]))
        defaults.set(Data([2]), forKey: ImageStore.legacyDefaultsKey)
        store.migrateLegacyIfNeeded(defaults: defaults)
        XCTAssertEqual(store.load(), Data([1]))
        XCTAssertNil(defaults.data(forKey: ImageStore.legacyDefaultsKey))
    }
}
