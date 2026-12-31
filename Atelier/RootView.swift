import SwiftUI

/// The app's three spaces: camera, gallery and lessons.
struct RootView: View {
    enum Tab { case camera, gallery, learn }

    @State private var tab: Tab = .camera
    @State private var guide: CompositionGuide = .thirds
    @State private var preset: Preset = .natural
    @State private var brief: Brief?
    @StateObject private var progress = LessonProgress()
    @StateObject private var challenges = ChallengeStore()
    @StateObject private var presets = PresetStore()
    @StateObject private var goldenHour = GoldenHourAlerts()
    @ObservedObject private var library = CaptureLibrary.shared

    var body: some View {
        TabView(selection: $tab) {
            CameraView(guide: $guide, preset: $preset, brief: $brief) {
                tab = .gallery
            }
            .tabItem { Label("Camera", systemImage: "camera") }
            .tag(Tab.camera)

            GalleryView()
                .tabItem { Label("Gallery", systemImage: "photo.on.rectangle") }
                .tag(Tab.gallery)

            LearnView { newBrief, newGuide, newPreset in
                guide = newGuide
                preset = newPreset
                brief = newBrief
                tab = .camera
            }
            .tabItem { Label("Learn", systemImage: "book") }
            .tag(Tab.learn)
        }
        .tint(.yellow)
        .environmentObject(progress)
        .environmentObject(challenges)
        .environmentObject(presets)
        .environmentObject(goldenHour)
        .environmentObject(library)
        .onAppear { goldenHour.refresh() }
        // A shared preset link or QR code: add it and show it in the camera.
        .onOpenURL { url in
            if let imported = presets.importPreset(from: url) {
                preset = imported
                tab = .camera
            }
        }
    }
}
