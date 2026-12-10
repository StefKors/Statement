import XCTest
import CoreImage
import ImageIO
import UniformTypeIdentifiers
@testable import Statement

enum TestImages {
    /// A solid-colour CIImage with a finite extent.
    static func solid(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, size: Int = 64, width: Int? = nil) -> CIImage {
        CIImage(color: CIColor(red: r, green: g, blue: b, colorSpace: Renderer.srgb)!)
            .cropped(to: CGRect(x: 0, y: 0, width: width ?? size, height: size))
    }

    static func pngData(_ image: CIImage) -> Data {
        try! Renderer.encode(image, as: .png)
    }

    /// 8-bit RGBA pixel at (0,0) of the rendered image.
    static func pixel(_ image: CIImage) -> (r: Int, g: Int, b: Int) {
        let cg = Renderer.cgImage(from: image)!
        var px = [UInt8](repeating: 0, count: 4)
        let ctx = CGContext(data: &px, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                            space: Renderer.srgb, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
        return (Int(px[0]), Int(px[1]), Int(px[2]))
    }

    static func jpegData(properties: [CFString: Any] = [:]) -> Data {
        let cg = Renderer.cgImage(from: solid(0.2, 0.4, 0.6, size: 32))!
        let out = NSMutableData()
        let dest = CGImageDestinationCreateWithData(out, UTType.jpeg.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(dest, cg, properties as CFDictionary)
        precondition(CGImageDestinationFinalize(dest))
        return out as Data
    }
}
