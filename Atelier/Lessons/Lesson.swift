import Foundation

enum LessonCategory: String, CaseIterable, Identifiable {
    case composition = "Composition"
    case light = "Light"
    case tone = "Tone & Mood"
    case craft = "Camera Craft"

    var id: String { rawValue }

    var summary: String {
        switch self {
        case .composition: return "Where things go in the frame."
        case .light: return "Finding it, reading it, using it."
        case .tone: return "Deciding how a picture should feel."
        case .craft: return "Getting the most from the camera itself."
        }
    }
}

struct Lesson: Identifiable, Hashable {
    let id: String
    let category: LessonCategory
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
            category: .composition,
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
            category: .light,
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
            category: .tone,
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
            category: .composition,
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
            category: .composition,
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
            category: .composition,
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
        Lesson(
            id: "space",
            category: .composition,
            title: "Negative Space",
            tagline: "Say more by showing less.",
            symbol: "square.dashed",
            idea: "Empty areas are not wasted. A small subject surrounded by plain sky, wall or water looks isolated, calm or tiny, depending on how much room you give it. The emptiness becomes part of the meaning.",
            steps: [
                "Find a plain background: sky, fog, a blank wall.",
                "Make the subject small, a tenth of the frame or less.",
                "Place it on a third-line crossing, facing into the space.",
                "Remove anything else that competes for attention.",
            ],
            prompt: "Keep the subject small and the rest empty.",
            guide: .thirds, preset: .highKey),
        Lesson(
            id: "frames",
            category: .composition,
            title: "Frames Within Frames",
            tagline: "Shoot through something.",
            symbol: "rectangle.inset.filled",
            idea: "Doorways, windows, arches and branches make a second border inside the picture. They add depth, hide clutter and tell the viewer exactly where to look.",
            steps: [
                "Look for an opening between you and the subject.",
                "Step back until the opening surrounds the subject.",
                "Tap the subject so the frame falls dark or soft.",
                "Keep the inner frame square to the edges of the picture.",
            ],
            prompt: "Surround your subject with a doorway, window or arch.",
            guide: .center, preset: .natural),
        Lesson(
            id: "silhouette",
            category: .light,
            title: "Backlight and Silhouette",
            tagline: "Put the light behind the subject.",
            symbol: "sun.max",
            idea: "Shooting toward the light turns a subject into pure outline. Detail disappears and shape does all the work, so choose subjects with a clear, readable profile.",
            steps: [
                "Stand so the brightest part of the scene is behind the subject.",
                "Tap the bright background to expose for it.",
                "Check the outline: limbs apart, profile clear, nothing overlapping.",
                "Get low to set the shape against open sky.",
            ],
            prompt: "Tap the bright background and watch the outline.",
            guide: .thirds, preset: .lowKey),
        Lesson(
            id: "mood",
            category: .tone,
            title: "Exposing for Mood",
            tagline: "Correct exposure is a choice, not a rule.",
            symbol: "plusminus.circle",
            idea: "The camera aims for a middle brightness, but pictures rarely feel best there. Darker reads as quiet, dramatic or private. Brighter reads as open, light and gentle. Decide the feeling first, then set the brightness to match.",
            steps: [
                "Shoot one scene with the Low Key preset.",
                "Shoot the same scene with High Key.",
                "Compare the two and name the feeling of each.",
                "Keep the one that matches what you felt standing there.",
            ],
            prompt: "Shoot this scene dark, then bright. Which feels right?",
            guide: .thirds, preset: .lowKey),
        Lesson(
            id: "raw",
            category: .craft,
            title: "Why Shoot RAW",
            tagline: "Keep everything the sensor saw.",
            symbol: "camera.aperture",
            idea: "A normal photo is finished in the phone: brightness, colour and sharpening are baked in and the rest is thrown away. A RAW file keeps the full sensor data, so highlights can be pulled back, shadows opened and colour changed later without the picture falling apart. Atelier saves the RAW next to the preset version, so you always have both.",
            steps: [
                "Set the format button at the top left to RAW (or ProRAW).",
                "Photograph a scene with bright sky and deep shadow.",
                "Open the photo in an editor and lower the highlights.",
                "Notice how much sky detail comes back compared with HEIF.",
            ],
            prompt: "Check the format button says RAW, then shoot a high-contrast scene.",
            guide: .none, preset: .natural),
    ]
}
