import CoreGraphics

/// Shape of the finished picture. The RAW file always keeps the full sensor.
enum AspectRatio: String, CaseIterable, Identifiable, Codable {
    case fourThree = "4:3"
    case threeTwo = "3:2"
    case sixteenNine = "16:9"
    case square = "1:1"

    var id: String { rawValue }

    /// Long side divided by short side.
    var ratio: CGFloat {
        switch self {
        case .fourThree: return 4.0 / 3.0
        case .threeTwo: return 3.0 / 2.0
        case .sixteenNine: return 16.0 / 9.0
        case .square: return 1
        }
    }

    /// Largest centred rectangle of this shape inside `bounds`, in the same
    /// orientation (portrait or landscape) as `bounds`.
    func rect(in bounds: CGRect) -> CGRect {
        let widthOverHeight = bounds.height >= bounds.width ? 1 / ratio : ratio
        var width = bounds.width
        var height = width / widthOverHeight
        if height > bounds.height {
            height = bounds.height
            width = height * widthOverHeight
        }
        return CGRect(x: bounds.midX - width / 2, y: bounds.midY - height / 2, width: width, height: height)
    }
}

/// Geometry applied when a capture is developed.
struct EditSettings: Codable, Hashable {
    var aspect: AspectRatio = .fourThree
    /// Rotation in degrees used to level the picture.
    var straighten: Double = 0
}
