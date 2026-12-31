import CoreGraphics
import CoreVideo
import Vision

/// A live suggestion for where the subject should sit.
struct CoachHint: Equatable {
    var text: String
    /// Where the subject is now, in unit coordinates of the cropped frame (origin top-left).
    var subject: CGPoint
    /// Where the active guide suggests it should be.
    var target: CGPoint
    var isGood: Bool
}

/// Finds the subject with on-device Vision and compares it with the active guide.
/// Nothing leaves the phone.
enum CompositionAnalyzer {
    // MARK: Subject detection

    static func subject(in pixelBuffer: CVPixelBuffer) -> CGPoint? {
        subject(with: VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .up, options: [:]))
    }

    static func subject(in image: CGImage) -> CGPoint? {
        subject(with: VNImageRequestHandler(cgImage: image, options: [:]))
    }

    private static func subject(with handler: VNImageRequestHandler) -> CGPoint? {
        let request = VNGenerateAttentionBasedSaliencyImageRequest()
        do {
            try handler.perform([request])
        } catch {
            return nil
        }
        guard let box = request.results?.first?.salientObjects?.first?.boundingBox,
              box.width * box.height < 0.7 else { return nil }
        // Vision's origin is bottom-left; the rest of the app uses top-left.
        return CGPoint(x: box.midX, y: 1 - box.midY)
    }

    // MARK: Guide comparison

    static func targets(for guide: CompositionGuide) -> [CGPoint] {
        func corners(_ a: CGFloat, _ b: CGFloat) -> [CGPoint] {
            [CGPoint(x: a, y: a), CGPoint(x: b, y: a), CGPoint(x: a, y: b), CGPoint(x: b, y: b)]
        }
        switch guide {
        case .thirds: return corners(1.0 / 3.0, 2.0 / 3.0)
        case .phi: return corners(0.382, 0.618)
        case .spiral: return [CGPoint(x: 0.724, y: 0.724)]
        case .center: return [CGPoint(x: 0.5, y: 0.5)]
        case .none, .diagonals: return []
        }
    }

    private struct Placement {
        var target: CGPoint
        var distance: CGFloat
        var direction: String
    }

    private static func placement(of subject: CGPoint, guide: CompositionGuide) -> Placement? {
        let nearest = targets(for: guide).min { a, b in
            hypot(a.x - subject.x, a.y - subject.y) < hypot(b.x - subject.x, b.y - subject.y)
        }
        guard let target = nearest else { return nil }
        let dx = target.x - subject.x, dy = target.y - subject.y
        let direction: String
        if abs(dx) >= abs(dy) {
            direction = dx > 0 ? "right" : "left"
        } else {
            direction = dy > 0 ? "down" : "up"
        }
        return Placement(target: target, distance: hypot(dx, dy), direction: direction)
    }

    static func hint(subject: CGPoint, guide: CompositionGuide) -> CoachHint? {
        guard let placement = placement(of: subject, guide: guide) else { return nil }
        let good = placement.distance < 0.08
        return CoachHint(text: good ? "Nicely placed" : "Shift the subject \(placement.direction)",
                         subject: subject,
                         target: placement.target,
                         isGood: good)
    }

    // MARK: After-shot feedback

    /// A short critique of a finished photo.
    /// - Parameters:
    ///   - tilt: degrees off level when the shutter fired, if known.
    ///   - highlights/shadows: fraction of the frame clipped to white/black.
    static func critique(image: CGImage,
                         guide: CompositionGuide,
                         tilt: Double?,
                         highlights: Float,
                         shadows: Float) -> [String] {
        var lines: [String] = []

        if !targets(for: guide).isEmpty {
            if let subject = subject(in: image), let placement = placement(of: subject, guide: guide) {
                if placement.distance < 0.1 {
                    lines.append("Composition: the subject sits right where the \(guide.rawValue) guide suggests.")
                } else {
                    lines.append("Composition: the subject is off the \(guide.rawValue) points. Next time shift it \(placement.direction) in the frame.")
                }
            } else {
                lines.append("Composition: no single subject stood out. Get closer or simplify the frame.")
            }
        }

        if let tilt {
            if abs(tilt) > 1.5 {
                lines.append(String(format: "Level: the frame is tilted about %.0f°. Straighten it in the Gallery, or watch the level line.", abs(tilt)))
            } else {
                lines.append("Level: straight.")
            }
        }

        if highlights > 0.05 {
            lines.append(String(format: "Exposure: about %.0f%% of the frame is blown out to white. Tap the brightest area before shooting.", highlights * 100))
        } else if shadows > 0.3 {
            lines.append(String(format: "Exposure: about %.0f%% of the frame is pure black. Good for a moody look; otherwise tap a darker area to brighten.", shadows * 100))
        } else {
            lines.append("Exposure: detail is held in both highlights and shadows.")
        }

        return lines
    }
}
