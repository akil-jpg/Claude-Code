import SwiftUI

enum CompositionGuide: String, CaseIterable, Identifiable {
    case none = "Off"
    case thirds = "Rule of Thirds"
    case phi = "Golden Grid"
    case spiral = "Golden Spiral"
    case diagonals = "Diagonals"
    case center = "Center & Symmetry"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .none: return "square"
        case .thirds: return "grid"
        case .phi: return "squareshape.split.3x3"
        case .spiral: return "hurricane"
        case .diagonals: return "line.diagonal"
        case .center: return "plus"
        }
    }
}

/// Draws the selected guide over the viewfinder.
struct GuideOverlay: View {
    let guide: CompositionGuide

    var body: some View {
        GuideShape(guide: guide)
            .stroke(.white.opacity(0.7), lineWidth: 1)
            .shadow(color: .black.opacity(0.5), radius: 1)
            .allowsHitTesting(false)
    }
}

struct GuideShape: Shape {
    let guide: CompositionGuide

    func path(in rect: CGRect) -> Path {
        switch guide {
        case .none:
            return Path()
        case .thirds:
            return grid(in: rect, fractions: [1.0 / 3.0, 2.0 / 3.0])
        case .phi:
            // Lines at 1/φ² and 1/φ of each side.
            return grid(in: rect, fractions: [0.382, 0.618])
        case .diagonals:
            var path = Path()
            path.move(to: CGPoint(x: rect.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.move(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            return path
        case .center:
            var path = Path()
            path.move(to: CGPoint(x: rect.midX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
            path.move(to: CGPoint(x: rect.minX, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            return path
        case .spiral:
            return spiral(in: rect)
        }
    }

    private func grid(in rect: CGRect, fractions: [CGFloat]) -> Path {
        var path = Path()
        for f in fractions {
            let x = rect.minX + rect.width * f
            let y = rect.minY + rect.height * f
            path.move(to: CGPoint(x: x, y: rect.minY))
            path.addLine(to: CGPoint(x: x, y: rect.maxY))
            path.move(to: CGPoint(x: rect.minX, y: y))
            path.addLine(to: CGPoint(x: rect.maxX, y: y))
        }
        return path
    }

    /// Golden spiral built from quarter arcs in a φ×1 rectangle, then
    /// stretched to fill `rect` (and turned on its side for portrait frames).
    private func spiral(in rect: CGRect) -> Path {
        let phi: CGFloat = 1.618034
        var x: CGFloat = 0, y: CGFloat = 0, w: CGFloat = phi, h: CGFloat = 1
        var path = Path()
        path.move(to: CGPoint(x: 0, y: 1))

        for step in 0..<9 {
            switch step % 4 {
            case 0: // square on the left
                let s = h
                path.addArc(center: CGPoint(x: x + s, y: y + s), radius: s,
                            startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false)
                x += s; w -= s
            case 1: // square on top
                let s = w
                path.addArc(center: CGPoint(x: x, y: y + s), radius: s,
                            startAngle: .degrees(270), endAngle: .degrees(360), clockwise: false)
                y += s; h -= s
            case 2: // square on the right
                let s = h
                path.addArc(center: CGPoint(x: x + w - s, y: y), radius: s,
                            startAngle: .degrees(0), endAngle: .degrees(90), clockwise: false)
                w -= s
            default: // square on the bottom
                let s = w
                path.addArc(center: CGPoint(x: x + w, y: y + h - s), radius: s,
                            startAngle: .degrees(90), endAngle: .degrees(180), clockwise: false)
                h -= s
            }
        }

        var transform: CGAffineTransform
        if rect.width >= rect.height {
            transform = CGAffineTransform(scaleX: rect.width / phi, y: rect.height)
        } else {
            // Swap axes so the long side of the spiral runs down the frame.
            transform = CGAffineTransform(a: 0, b: rect.height / phi, c: rect.width, d: 0, tx: 0, ty: 0)
        }
        transform = transform.concatenating(CGAffineTransform(translationX: rect.minX, y: rect.minY))
        return path.applying(transform)
    }
}
