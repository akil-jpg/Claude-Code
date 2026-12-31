# Atelier

An iPhone camera app that helps people make more deliberate, artful photographs
through **presets**, **composition guides** and short **lessons**, built on RAW capture.

## What is here

| Area | Files | What it does |
| --- | --- | --- |
| RAW camera | `Atelier/Camera/CameraService.swift` | AVFoundation session on the wide camera. Captures Bayer RAW (DNG), Apple ProRAW on Pro models, or HEIF. Tap to focus and expose. |
| Developing | `Atelier/Camera/Developer.swift` | Renders the DNG through `CIRAWFilter` with the chosen preset. The developed HEIF and the untouched DNG are saved to Photos as one RAW + rendered asset. |
| Presets | `Atelier/Presets/Preset.swift` | A look = live exposure compensation + a develop recipe (warmth, contrast, saturation, vignette). |
| Guides | `Atelier/Guides/CompositionGuide.swift` | Rule of thirds, golden grid, golden spiral, diagonals, centre cross, drawn over the viewfinder. |
| Learn tab | `Atelier/Lessons/`, `Atelier/RootView.swift` | A dedicated lessons space: eleven lessons grouped into Composition, Light, Tone & Mood and Camera Craft, with progress that persists between launches. "Practise in Camera" switches to the camera with the matching guide, preset and a coaching prompt; taking a photo ticks the lesson off. |

## Running it

1. Open `Atelier.xcodeproj` in Xcode 16 or later.
2. Select the Atelier target, then Signing & Capabilities, and pick your team.
   Change the bundle identifier from `com.example.Atelier` to your own.
3. Run on a real iPhone (iOS 17+). The Simulator has no camera.

## Known limits of this first version

- The viewfinder shows a preset's exposure change live, but colour, contrast and
  vignette are applied when the photo is developed, not in the preview.
- Back wide camera only; no lens switching, zoom or manual shutter/ISO yet.
- No in-app gallery or editing; photos go straight to the Photos library.
