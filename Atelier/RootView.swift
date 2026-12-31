import SwiftUI

/// The app's two spaces: the camera and the lessons.
struct RootView: View {
    enum Tab { case camera, learn }

    @State private var tab: Tab = .camera
    @State private var guide: CompositionGuide = .thirds
    @State private var preset: Preset = .natural
    @State private var practising: Lesson?
    @StateObject private var progress = LessonProgress()

    var body: some View {
        TabView(selection: $tab) {
            CameraView(guide: $guide, preset: $preset, practising: $practising)
                .tabItem { Label("Camera", systemImage: "camera") }
                .tag(Tab.camera)

            LearnView { lesson in
                guide = lesson.guide
                preset = lesson.preset
                practising = lesson
                tab = .camera
            }
            .tabItem { Label("Learn", systemImage: "book") }
            .tag(Tab.learn)
        }
        .tint(.yellow)
        .environmentObject(progress)
    }
}
