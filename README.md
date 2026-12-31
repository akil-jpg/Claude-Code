# Atelier

An iPhone camera app that helps people make more deliberate, artful photographs
through **presets**, **composition guides**, live **coaching** and short **lessons**,
built on RAW capture.

## What is here

| Area | Files | What it does |
| --- | --- | --- |
| RAW camera | `Atelier/Camera/CameraService.swift` | Captures Bayer RAW (DNG), Apple ProRAW on Pro models, or HEIF. Back lenses (ultra-wide, wide, tele) and front camera, pinch zoom, tap to focus, self-timer, aspect ratios. Volume buttons and Camera Control fire the shutter while the app is open. |
| Live preview | `Camera/CameraPreview.swift`, `Presets/Look.swift` | The viewfinder is rendered through the same recipe code as the final photo, so the preset look is visible before shooting. |
| Manual controls | `Camera/ManualControlsView.swift` | Shutter speed, ISO, white balance and manual focus with focus peaking. |
| Exposure aids | `Camera/Readouts.swift`, `Camera/LevelMonitor.swift` | Live histogram, highlight warning stripes and a level line. |
| Composition coach | `Coaching/CompositionAnalyzer.swift` | On-device Vision finds the subject and suggests where to move it for the active guide. After each shot it writes a short critique (placement, level, exposure). |
| Presets | `Atelier/Presets/` | Six built-in looks plus custom presets, shareable by link or QR code (`atelier://preset?...`). |
| Guides | `Atelier/Guides/CompositionGuide.swift` | Rule of thirds, golden grid, golden spiral, diagonals, centre cross. |
| Gallery | `Atelier/Gallery/` | Every capture is kept in the app. Change the look (re-developed from the RAW), crop, straighten, read feedback, export a copy to Photos. |
| Learn tab | `Atelier/Lessons/` | Eleven lessons by topic with progress, a weekly challenge with streaks, and golden hour alerts an hour before local sunset. |

## Running it

1. Open `Atelier.xcodeproj` in Xcode 16 or later.
2. Select the Atelier target, then Signing & Capabilities, and pick your team.
   Change the bundle identifier from `com.example.Atelier` to your own.
3. Run on a real iPhone (iOS 17+). The Simulator has no camera.

## Known limits

- Not yet compiled or run on a device; written without access to Xcode.
- Launching from the Lock Screen or from Camera Control while locked is not
  included. It needs a separate capture-extension target, best added in Xcode.
- Originals are kept in the app's Documents folder as well as in Photos. RAW
  files are large (roughly 25-75 MB each), so the gallery will need a storage
  management option.
- The viewfinder look is drawn on the CPU-facing CGImage path for simplicity; a
  Metal view would be more efficient if frame rate is a problem on older phones.
- Photo feedback is rule-based (subject position, tilt, clipping), not a full
  aesthetic critique.
