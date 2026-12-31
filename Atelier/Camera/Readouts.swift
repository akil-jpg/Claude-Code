import SwiftUI

/// Live brightness histogram.
struct HistogramView: View {
    @ObservedObject var live: LiveAnalysis

    var body: some View {
        GeometryReader { geo in
            let bins = live.histogram.bins
            Path { path in
                guard !bins.isEmpty else { return }
                let barWidth = geo.size.width / CGFloat(bins.count)
                for (index, value) in bins.enumerated() {
                    let barHeight = CGFloat(value) * geo.size.height
                    path.addRect(CGRect(x: CGFloat(index) * barWidth,
                                        y: geo.size.height - barHeight,
                                        width: barWidth,
                                        height: barHeight))
                }
            }
            .fill(.white.opacity(0.85))
        }
        .frame(width: 96, height: 44)
        .padding(4)
        .background(.black.opacity(0.45), in: RoundedRectangle(cornerRadius: 6))
        .accessibilityLabel("Brightness histogram")
    }
}

/// Dot on the detected subject and a ring where the guide suggests it should go.
struct CoachMarkers: View {
    @ObservedObject var live: LiveAnalysis

    var body: some View {
        GeometryReader { geo in
            if let hint = live.hint {
                let color: Color = hint.isGood ? .green : .yellow
                Circle()
                    .stroke(color, lineWidth: 2)
                    .frame(width: 34, height: 34)
                    .position(x: hint.target.x * geo.size.width, y: hint.target.y * geo.size.height)
                Circle()
                    .fill(color)
                    .frame(width: 10, height: 10)
                    .position(x: hint.subject.x * geo.size.width, y: hint.subject.y * geo.size.height)
            }
        }
        .accessibilityHidden(true)
    }
}

/// The coach's one-line suggestion.
struct CoachText: View {
    @ObservedObject var live: LiveAnalysis

    var body: some View {
        if let hint = live.hint {
            Text(hint.text)
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(.black.opacity(0.55), in: Capsule())
                .foregroundStyle(hint.isGood ? Color.green : Color.white)
        }
    }
}

/// Darkens the part of the viewfinder outside the chosen shape.
struct CropMask: Shape {
    let crop: CGRect

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addRect(rect)
        path.addRect(crop)
        return path
    }
}
