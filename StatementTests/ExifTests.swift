import XCTest
import ImageIO
@testable import Statement

final class ExifTests: XCTestCase {
    func testParsesCoreFields() {
        let exif = Exif(properties: [kCGImagePropertyExifDictionary: [
            kCGImagePropertyExifISOSpeedRatings: [200],
            kCGImagePropertyExifExposureTime: 0.004,
            kCGImagePropertyExifFNumber: 1.8,
            kCGImagePropertyExifFocalLenIn35mmFilm: 26,
            kCGImagePropertyExifPixelXDimension: 4032,
            kCGImagePropertyExifPixelYDimension: 3024,
        ] as [CFString: Any]])
        XCTAssertEqual(exif.ISOSpeedRatings, [200])
        XCTAssertEqual(exif.exposureTime!, 0.004, accuracy: 1e-9)
        XCTAssertEqual(exif.fstop!, 1.8, accuracy: 1e-9)
        XCTAssertEqual(exif.focalLenIn35mmFilm, 26)
        XCTAssertEqual(exif.width, 4032)
        XCTAssertEqual(exif.height, 3024)
    }

    func testFractionalExposureBiasIsKept() {
        // previously `as? Int` silently dropped values like -0.67
        let exif = Exif(properties: [kCGImagePropertyExifDictionary: [kCGImagePropertyExifExposureBiasValue: -0.67] as [CFString: Any]])
        XCTAssertEqual(exif.exposureBias!, -0.67, accuracy: 1e-9)
    }

    func testDateTimeOriginalIsParsed() throws {
        let exif = Exif(properties: [kCGImagePropertyExifDictionary: [kCGImagePropertyExifDateTimeOriginal: "2023:05:09 14:30:15"] as [CFString: Any]])
        let date = try XCTUnwrap(exif.createTime)
        let c = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        XCTAssertEqual([c.year, c.month, c.day, c.hour, c.minute, c.second], [2023, 5, 9, 14, 30, 15])
    }

    func testLensModelSplitsDeviceAndDescription() {
        let exif = Exif(properties: [kCGImagePropertyExifDictionary: [
            kCGImagePropertyExifLensModel: "iPhone 14 Pro back camera 6.86mm f/1.78",
        ] as [CFString: Any]])
        XCTAssertEqual(exif.device, "iPhone 14 Pro")
        XCTAssertEqual(exif.deviceDescription, "back camera 6.86mm f/1.78")
    }

    func testGPSSignComesFromReference() throws {
        let gps: [CFString: Any] = [
            kCGImagePropertyGPSLatitude: 33.86, kCGImagePropertyGPSLatitudeRef: "S",
            kCGImagePropertyGPSLongitude: 151.21, kCGImagePropertyGPSLongitudeRef: "E",
        ]
        let exif = Exif(properties: [kCGImagePropertyExifDictionary: [:] as [CFString: Any], kCGImagePropertyGPSDictionary: gps])
        let loc = try XCTUnwrap(exif.location)
        XCTAssertEqual(loc.latitude, -33.86, accuracy: 1e-9)
        XCTAssertEqual(loc.longitude, 151.21, accuracy: 1e-9)

        let west = Exif(properties: [kCGImagePropertyExifDictionary: [:] as [CFString: Any], kCGImagePropertyGPSDictionary: [
            kCGImagePropertyGPSLatitude: 51.5, kCGImagePropertyGPSLatitudeRef: "N",
            kCGImagePropertyGPSLongitude: 0.12, kCGImagePropertyGPSLongitudeRef: "W",
        ] as [CFString: Any]])
        XCTAssertEqual(west.location?.longitude ?? 0, -0.12, accuracy: 1e-9)
    }

    func testMissingExifYieldsEmptyValue() {
        let exif = Exif(properties: [:])
        XCTAssertNil(exif.width)
        XCTAssertNil(exif.location)
        XCTAssertNil(Exif(data: Data([0, 1, 2])).width)
    }

    func testRoundTripThroughRealJPEG() {
        let jpeg = TestImages.jpegData(properties: [
            kCGImagePropertyExifDictionary: [kCGImagePropertyExifFNumber: 2.8, kCGImagePropertyExifISOSpeedRatings: [400]],
        ])
        let exif = Exif(data: jpeg)
        XCTAssertEqual(exif.fstop ?? 0, 2.8, accuracy: 1e-6)
        XCTAssertEqual(exif.ISOSpeedRatings, [400])
    }
}
