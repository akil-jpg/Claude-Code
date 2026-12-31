import CoreImage
import ImageIO
import UIKit

/// Turns a capture (DNG or HEIF) into a finished image.
final class Developer {
    static let shared = Developer()

    private let context = CIContext()

    // MARK: Full-resolution developing

    func develop(data: Data, isRaw: Bool, recipe: DevelopRecipe, edit: EditSettings) -> Data? {
        guard let base = baseImage(data: data, isRaw: isRaw, scale: 1) else { return nil }
        return encode(render(base: base, recipe: recipe, edit: edit))
    }

    // MARK: Editing

    /// Loads a capture for on-screen editing at a fraction of full size.
    func loadBase(url: URL, isRaw: Bool, scale: CGFloat) -> CIImage? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return baseImage(data: data, isRaw: isRaw, scale: scale)
    }

    func previewImage(base: CIImage, recipe: DevelopRecipe, edit: EditSettings) -> UIImage? {
        let image = render(base: base, recipe: recipe, edit: edit)
        guard let cgImage = context.createCGImage(image, from: image.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }

    // MARK: Pipeline

    private func baseImage(data: Data, isRaw: Bool, scale: CGFloat) -> CIImage? {
        if isRaw {
            guard let raw = CIRAWFilter(imageData: data, identifierHint: "com.adobe.raw-image") else { return nil }
            raw.scaleFactor = Float(scale)
            return raw.outputImage
        }
        guard let decoded = CIImage(data: data, options: [.applyOrientationProperty: true]) else { return nil }
        if scale == 1 { return decoded }
        return decoded.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
    }

    /// Straighten, crop to shape, then apply the look.
    func render(base: CIImage, recipe: DevelopRecipe, edit: EditSettings) -> CIImage {
        let extent = base.extent
        var image = base
        var frame = extent

        if edit.straighten != 0 {
            let angle = CGFloat(edit.straighten) * .pi / 180
            let transform = CGAffineTransform(translationX: extent.midX, y: extent.midY)
                .rotated(by: angle)
                .translatedBy(x: -extent.midX, y: -extent.midY)
            image = image.transformed(by: transform)
            // Largest same-shaped rectangle that fits inside the rotated picture.
            let c = abs(cos(angle)), s = abs(sin(angle))
            let scale = min(extent.width / (extent.width * c + extent.height * s),
                            extent.height / (extent.width * s + extent.height * c))
            frame = CGRect(x: extent.midX - extent.width * scale / 2,
                           y: extent.midY - extent.height * scale / 2,
                           width: extent.width * scale,
                           height: extent.height * scale)
        }

        let crop = edit.aspect.rect(in: frame).integral
        image = image.cropped(to: crop)
            .transformed(by: CGAffineTransform(translationX: -crop.minX, y: -crop.minY))
        return Look.apply(recipe, to: image)
    }

    private func encode(_ image: CIImage) -> Data? {
        let colorSpace = CGColorSpace(name: CGColorSpace.displayP3) ?? CGColorSpaceCreateDeviceRGB()
        return context.heifRepresentation(of: image, format: .RGBA8, colorSpace: colorSpace, options: [:])
            ?? context.jpegRepresentation(of: image, colorSpace: colorSpace, options: [:])
    }

    func thumbnail(from data: Data, maxPixelSize: Int = 360) -> UIImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return UIImage(cgImage: cgImage)
    }
}
