//
//  Exif.swift
//  Statement
//
//  Created by Stef Kors on 09/05/2023.
//

import SwiftUI
import ImageIO

/// based on: https://github.com/hipposan/Oslo/blob/3a15ab4f0ec5209723b17ed9501f26bcf6ab526c/Oslo/OperationService.swift#L84
struct Exif {
    var aperture:  CGFloat? = nil
    var brightness:  CGFloat? = nil
    var colorSpace:  Int? = nil
    var createTime:  Date? = nil
    var exposureBias:  CGFloat? = nil
    var exposureMode:  Int? = nil
    var exposureProgram:  Int? = nil
    var exposureTime:  CGFloat? = nil
    var fstop:  CGFloat? = nil
    var flashValue:  Int? = nil
    var focalLenIn35mmFilm:  Int? = nil
    var focalLength:  CGFloat? = nil
    var ISOSpeedRatings:  [Int]? = nil
    var device: String? = nil
    var deviceDescription: String? = nil
    var lensMake:  String? = nil
    var lensModel:  String? = nil
    var lensSpecification:  [CGFloat]? = nil
    var meteringMode:  Int? = nil
    var offsetTime:  String? = nil
    var offsetTimeDigitized:  String? = nil
    var offsetTimeOriginal:  String? = nil
    var width:  Int? = nil
    var height:  Int? = nil
    var sceneCaptureType:  Int? = nil
    var sceneType:  Int? = nil
    var sensingMethod:  Int? = nil
    var shutterSpeedValue:  CGFloat? = nil
    var whiteBalance:  Int? = nil
    var location: MapLocation? = nil

    init() { }

    init(data: Data) {
        var properties: [CFString: Any] = [:]
        if let source = CGImageSourceCreateWithData(data as CFData, nil),
           let copied = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] {
            properties = copied
        }
        self.init(properties: properties)
    }

    /// Parses an ImageIO properties dictionary (testable without image data).
    init(properties: [CFString: Any]) {
        guard let data = properties[kCGImagePropertyExifDictionary] as? [CFString: Any] else { return }
        func number(_ key: CFString) -> Double? { (data[key] as? NSNumber)?.doubleValue }
        func integer(_ key: CFString) -> Int? { (data[key] as? NSNumber)?.intValue }

        self.aperture = number(kCGImagePropertyExifApertureValue).map { CGFloat($0) }
        self.brightness = number(kCGImagePropertyExifBrightnessValue).map { CGFloat($0) }
        self.colorSpace = integer(kCGImagePropertyExifColorSpace)
        // EXIF stores dates as "yyyy:MM:dd HH:mm:ss" strings, never as Date.
        if let raw = data[kCGImagePropertyExifDateTimeOriginal] as? String {
            self.createTime = Exif.dateFormatter.date(from: raw)
        }
        self.exposureBias = number(kCGImagePropertyExifExposureBiasValue).map { CGFloat($0) }
        self.exposureMode = integer(kCGImagePropertyExifExposureMode)
        self.exposureProgram = integer(kCGImagePropertyExifExposureProgram)
        self.exposureTime = number(kCGImagePropertyExifExposureTime).map { CGFloat($0) }
        self.fstop = number(kCGImagePropertyExifFNumber).map { CGFloat($0) }
        self.flashValue = integer(kCGImagePropertyExifFlash)
        self.focalLenIn35mmFilm = integer(kCGImagePropertyExifFocalLenIn35mmFilm)
        self.focalLength = number(kCGImagePropertyExifFocalLength).map { CGFloat($0) }
        self.ISOSpeedRatings = (data[kCGImagePropertyExifISOSpeedRatings] as? [NSNumber])?.map(\.intValue)
        self.lensMake = data[kCGImagePropertyExifLensMake] as? String
        self.lensModel = data[kCGImagePropertyExifLensModel] as? String
        if let lensModel {
            let parts = lensModel.components(separatedBy: .whitespaces)
            if let splitIndex = parts.firstIndex(where: { $0 == "front" || $0 == "back" }) {
                self.device = parts.prefix(splitIndex).joined(separator: " ")
                self.deviceDescription = parts.dropFirst(splitIndex).joined(separator: " ")
            }
        }
        self.lensSpecification = (data[kCGImagePropertyExifLensSpecification] as? [NSNumber])?.map { CGFloat($0.doubleValue) }
        self.meteringMode = integer(kCGImagePropertyExifMeteringMode)
        self.offsetTime = data[kCGImagePropertyExifOffsetTime] as? String
        self.offsetTimeDigitized = data[kCGImagePropertyExifOffsetTimeDigitized] as? String
        self.offsetTimeOriginal = data[kCGImagePropertyExifOffsetTimeOriginal] as? String
        self.width = integer(kCGImagePropertyExifPixelXDimension)
        self.height = integer(kCGImagePropertyExifPixelYDimension)
        self.sceneCaptureType = integer(kCGImagePropertyExifSceneCaptureType)
        self.sceneType = integer(kCGImagePropertyExifSceneType)
        self.sensingMethod = integer(kCGImagePropertyExifSensingMethod)
        self.shutterSpeedValue = number(kCGImagePropertyExifShutterSpeedValue).map { CGFloat($0) }
        self.whiteBalance = integer(kCGImagePropertyExifWhiteBalance)

        if let gps = properties[kCGImagePropertyGPSDictionary] as? [CFString: Any],
           var latitude = (gps[kCGImagePropertyGPSLatitude] as? NSNumber)?.doubleValue,
           var longitude = (gps[kCGImagePropertyGPSLongitude] as? NSNumber)?.doubleValue {
            // Coordinates are stored unsigned; the sign lives in the S / W reference.
            if (gps[kCGImagePropertyGPSLatitudeRef] as? String)?.uppercased() == "S" { latitude = -latitude }
            if (gps[kCGImagePropertyGPSLongitudeRef] as? String)?.uppercased() == "W" { longitude = -longitude }
            self.location = MapLocation(latitude: latitude, longitude: longitude)
        }
    }

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy:MM:dd HH:mm:ss"
        return formatter
    }()
}
