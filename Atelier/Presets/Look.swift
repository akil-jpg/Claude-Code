import CoreImage

/// The one place a recipe becomes pixels. Used for the live viewfinder, the
/// developed photo and the gallery editor, so all three match.
enum Look {
    static func apply(_ recipe: DevelopRecipe, to source: CIImage) -> CIImage {
        var image = source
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
        return image
    }
}

/// Exposure and focus aids drawn into the viewfinder only.
enum PreviewEffects {
    /// Red and white stripes over areas that are blown out in `source`.
    static func zebras(over image: CIImage, source: CIImage) -> CIImage {
        let mask = source
            .applyingFilter("CIColorControls", parameters: [kCIInputSaturationKey: 0])
            .applyingFilter("CIColorThreshold", parameters: ["inputThreshold": 0.97])
        let generator = CIFilter(name: "CIStripesGenerator", parameters: [
            "inputColor0": CIColor.red,
            "inputColor1": CIColor.white,
            "inputWidth": 6,
            "inputSharpness": 1,
        ])
        guard let stripes = generator?.outputImage?
            .transformed(by: CGAffineTransform(rotationAngle: .pi / 4))
            .cropped(to: image.extent) else { return image }
        return stripes.applyingFilter("CIBlendWithMask", parameters: [
            kCIInputBackgroundImageKey: image,
            kCIInputMaskImageKey: mask,
        ])
    }

    /// Red outlines on whatever is sharp in `source`.
    static func focusPeaking(over image: CIImage, source: CIImage) -> CIImage {
        let edges = source
            .applyingFilter("CIEdges", parameters: [kCIInputIntensityKey: 4])
            .applyingFilter("CIColorMatrix", parameters: [
                "inputRVector": CIVector(x: 1, y: 1, z: 1, w: 0),
                "inputGVector": CIVector(x: 0, y: 0, z: 0, w: 0),
                "inputBVector": CIVector(x: 0, y: 0, z: 0, w: 0),
            ])
            .cropped(to: image.extent)
        return edges.applyingFilter("CIAdditionCompositing", parameters: [
            kCIInputBackgroundImageKey: image,
        ])
    }
}
