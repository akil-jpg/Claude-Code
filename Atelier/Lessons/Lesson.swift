import Foundation

struct Lesson: Identifiable, Hashable {
    let id: String
    let title: String
    let tagline: String
    let symbol: String
    let idea: String
    let steps: [String]
    /// Short coaching line shown over the viewfinder while practising.
    let prompt: String
    let guide: CompositionGuide
    let preset: Preset

    static let all: [Lesson] = [
        Lesson(
            id: "thirds",
            title: "The Rule of Thirds",
            tagline: "Move the subject off-centre.",
            symbol: "grid",
            idea: "A subject in the dead centre feels static. Placing it on one of the four points where the third-lines cross gives the eye somewhere to travel and leaves room for the scene to breathe.",
            steps: [
                "Pick one clear subject.",
                "Put it on a crossing point, not in the middle.",
                "If it is looking or moving somewhere, leave the empty space in front of it.",
                "Rest horizons on the upper or lower line, never through the middle.",
            ],
            prompt: "Place your subject where two lines cross.",
            guide: .thirds, preset: .natural),
        Lesson(
            id: "light",
            title: "Chasing Warm Light",
            tagline: "Shoot the hour after sunrise or before sunset.",
            symbol: "sun.horizon",
            idea: "Low sun is soft, directional and warm. It rakes across surfaces and shows texture that midday light flattens. The light is the subject; everything else is what it lands on.",
            steps: [
                "Go out in the first or last hour of daylight.",
                "Stand so the light comes from the side of your subject.",
                "Look for long shadows and use them as shapes.",
                "Expose a little dark to keep colour in the sky.",
            ],
            prompt: "Turn until the light hits your subject from the side.",
            guide: .phi, preset: .goldenHour),
        Lesson(
            id: "shadow",
            title: "Seeing in Black and White",
            tagline: "Compose with shape, not colour.",
            symbol: "circle.lefthalf.filled",
            idea: "Without colour, a picture is built from tone, line and texture. Strong black and white starts with strong contrast: one bright shape against dark, or one dark shape against bright.",
            steps: [
                "Squint. If the scene still reads, it will work in mono.",
                "Find hard light: a doorway, a window, a street lamp.",
                "Let the shadows go fully black. Detail there is optional.",
                "Tap the brightest part of the frame to expose for it.",
            ],
            prompt: "Tap the highlight, let the shadows go black.",
            guide: .diagonals, preset: .noir),
        Lesson(
            id: "lines",
            title: "Leading Lines",
            tagline: "Give the eye a path into the frame.",
            symbol: "line.diagonal",
            idea: "Roads, fences, shorelines and shadows all act as arrows. Lines that start at a corner and run toward your subject pull the viewer through the picture instead of leaving them at the surface.",
            steps: [
                "Find a line: a kerb, a railing, a row of lights.",
                "Get low so the line grows large in the foreground.",
                "Start it near a corner of the frame.",
                "Make sure it ends at something worth arriving at.",
            ],
            prompt: "Run a line from a corner to your subject.",
            guide: .diagonals, preset: .natural),
        Lesson(
            id: "symmetry",
            title: "Symmetry and Stillness",
            tagline: "Break the first rule on purpose.",
            symbol: "plus",
            idea: "Centring works when the scene is symmetrical: architecture, reflections, a face square to the lens. The picture feels calm and deliberate, but only if the alignment is exact.",
            steps: [
                "Stand precisely on the centre line of the scene.",
                "Hold the phone level and square to the subject.",
                "Match the left and right edges of the frame.",
                "For reflections, put the waterline on the horizontal guide.",
            ],
            prompt: "Line the scene's centre up with the cross.",
            guide: .center, preset: .mutedFilm),
        Lesson(
            id: "spiral",
            title: "The Golden Spiral",
            tagline: "Let the frame unwind toward the subject.",
            symbol: "hurricane",
            idea: "The spiral is a looser cousin of the rule of thirds. Put the point of interest at the tight end of the curl and let supporting shapes follow the sweep outward. It suits curves: staircases, coastlines, a turned shoulder.",
            steps: [
                "Find a scene with a natural curve.",
                "Put the most important detail in the eye of the spiral.",
                "Let the curve carry the rest of the frame.",
                "Keep the wide end of the spiral simple.",
            ],
            prompt: "Put the key detail in the eye of the spiral.",
            guide: .spiral, preset: .lowKey),
    ]
}
