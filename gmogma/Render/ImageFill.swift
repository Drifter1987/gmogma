//
//  ImageFill.swift
//  gmogma
//
//  Downsampling and caching for photos used as layer fills.
//

import UIKit
import ImageIO

enum ImageFill {
    /// The longest side a stored image fill is allowed to keep.
    static let maxPixelSize: CGFloat = 1024

    private static let cache = NSCache<NSString, UIImage>()

    /// Reads a picked photo at a capped size and re-encodes it so a small shape
    /// never carries a full-resolution photo in memory or on disk.
    static func downsampledData(from data: Data, maxPixelSize: CGFloat = maxPixelSize) -> Data? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }

        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
            kCGImageSourceShouldCacheImmediately: true
        ]

        guard let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return nil
        }

        let image = UIImage(cgImage: thumbnail)
        return image.jpegData(compressionQuality: 0.7)
    }

    static func image(for data: Data) -> UIImage? {
        let key = "\(data.count)-\(data.hashValue)" as NSString
        if let cached = cache.object(forKey: key) {
            return cached
        }

        guard let image = UIImage(data: data) else { return nil }
        cache.setObject(image, forKey: key)
        return image
    }

    /// Reads a single pixel of a rendered image, at the given pixel coordinate.
    static func color(in image: UIImage, at point: CGPoint) -> RGBAColor? {
        guard let cgImage = image.cgImage else { return nil }

        let x = Int(point.x.rounded(.down))
        let y = Int(point.y.rounded(.down))
        guard x >= 0, y >= 0, x < cgImage.width, y < cgImage.height else { return nil }
        guard let cropped = cgImage.cropping(to: CGRect(x: x, y: y, width: 1, height: 1)) else {
            return nil
        }

        var pixel = [UInt8](repeating: 0, count: 4)
        var sampled: RGBAColor?

        pixel.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(
                data: buffer.baseAddress,
                width: 1,
                height: 1,
                bitsPerComponent: 8,
                bytesPerRow: 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return }

            context.interpolationQuality = .none
            context.draw(cropped, in: CGRect(x: 0, y: 0, width: 1, height: 1))

            let alpha = Double(buffer[3]) / 255
            guard alpha > 0 else {
                sampled = RGBAColor(red: 0, green: 0, blue: 0, alpha: 0)
                return
            }

            sampled = RGBAColor(
                red: (Double(buffer[0]) / 255) / alpha,
                green: (Double(buffer[1]) / 255) / alpha,
                blue: (Double(buffer[2]) / 255) / alpha,
                alpha: alpha
            )
        }

        return sampled
    }
}
