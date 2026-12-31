import CoreImage
import ImageIO
import UIKit

/// Turns a capture (DNG or HEIF) into a finished image using a preset's recipe.
final class Developer {
    private let context = CIContext()

    func develop(data: Data, isRaw: Bool, recipe: DevelopRecipe) -> Data? {
        var image: CIImage
        if isRaw {
            guard let raw = CIRAWFilter(imageData: data, identifierHint: "com.adobe.raw-image"),
                  let output = raw.outputImage else { return nil }
            image = output
        } else {
            guard let decoded = CIImage(data: data, options: [.applyOrientationProperty: true]) else { return nil }
            image = decoded
        }

        if recipe.warmth != 0 {
            // Declaring a cooler source white point pushes the render warmer.
            image = image.applyingFilter("CITemperatureAndTint", parameters: [
                "inputNeutral": CIVector(x: CGFloat(6500 + recipe.warmth), y: 0),
                "inputTargetNeutral": CIVector(x: 6500, y: 0),
            ])
        }
        if recipe.saturation != 1 || recipe.contrast != 1 {
            image = image.applyingFilter("CIColorControls", parameters: [
                kCIInputSaturationKey: recipe.saturation,
                kCIInputContrastKey: recipe.contrast,
            ])
        }
        if recipe.vignette > 0 {
            image = image.applyingFilter("CIVignette", parameters: [
                kCIInputIntensityKey: recipe.vignette,
                kCIInputRadiusKey: 2.0,
            ])
        }

        let colorSpace = CGColorSpace(name: CGColorSpace.displayP3) ?? CGColorSpaceCreateDeviceRGB()
        return context.heifRepresentation(of: image, format: .RGBA8, colorSpace: colorSpace, options: [:])
            ?? context.jpegRepresentation(of: image, colorSpace: colorSpace, options: [:])
    }

    func thumbnail(from data: Data, maxPixelSize: Int = 240) -> UIImage? {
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
