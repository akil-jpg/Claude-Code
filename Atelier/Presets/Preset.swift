import Foundation

/// How a capture is rendered. Applied to the RAW data, so the original DNG
/// is never altered.
struct DevelopRecipe: Codable, Hashable {
    /// Shift in kelvin. Positive is warmer.
    var warmth: Float = 0
    /// 1 is neutral.
    var contrast: Float = 1
    /// 1 is neutral, 0 is black and white.
    var saturation: Float = 1
    /// 0 is off.
    var vignette: Float = 0
}

/// A look: an in-camera exposure choice plus a develop recipe.
struct Preset: Identifiable, Codable, Hashable {
    var id: String
    var name: String
    var note: String
    /// Exposure compensation in stops, applied while shooting.
    var exposureBias: Float = 0
    var recipe = DevelopRecipe()
    /// Made by the user rather than shipped with the app.
    var isCustom = false

    static let natural = Preset(id: "natural", name: "Natural",
                                note: "A faithful render. Start here.")

    static let goldenHour = Preset(id: "golden", name: "Golden Hour",
                                   note: "Warm, gently saturated light.",
                                   exposureBias: -0.3,
                                   recipe: DevelopRecipe(warmth: 900, contrast: 1.05, saturation: 1.12))

    static let noir = Preset(id: "noir", name: "Noir",
                             note: "High-contrast black and white.",
                             exposureBias: -0.3,
                             recipe: DevelopRecipe(contrast: 1.25, saturation: 0, vignette: 0.8))

    static let lowKey = Preset(id: "lowkey", name: "Low Key",
                               note: "Let the shadows fall to black.",
                               exposureBias: -1.3,
                               recipe: DevelopRecipe(contrast: 1.15, saturation: 0.95, vignette: 1.0))

    static let highKey = Preset(id: "highkey", name: "High Key",
                                note: "Bright, airy and soft.",
                                exposureBias: 0.8,
                                recipe: DevelopRecipe(contrast: 0.9, saturation: 0.9))

    static let mutedFilm = Preset(id: "film", name: "Muted Film",
                                  note: "Soft contrast, quiet colour.",
                                  recipe: DevelopRecipe(warmth: 300, contrast: 0.92, saturation: 0.75, vignette: 0.4))

    static let builtIn: [Preset] = [.natural, .goldenHour, .noir, .lowKey, .highKey, .mutedFilm]
}
