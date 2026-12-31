import SwiftUI
import UIKit

struct CameraView: View {
    @StateObject private var camera = CameraService()
    @State private var guide: CompositionGuide = .thirds
    @State private var preset: Preset = .natural
    @State private var practising: Lesson?
    @State private var showLessons = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            switch camera.status {
            case .denied:
                notice("Camera access is off",
                       detail: "Allow camera access in Settings to start shooting.",
                       showSettings: true)
            case .unavailable:
                notice("No camera available",
                       detail: "Atelier needs a real iPhone camera. The Simulator does not have one.",
                       showSettings: false)
            case .idle, .running:
                VStack(spacing: 12) {
                    topBar
                    viewfinder
                    presetStrip
                    bottomBar
                }
            }
        }
        .onAppear { camera.start() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { camera.start() } else if phase == .background { camera.stop() }
        }
        .onChange(of: preset) { _, newValue in
            camera.setExposureBias(newValue.exposureBias)
        }
        .sheet(isPresented: $showLessons) {
            LessonsView { lesson in
                guide = lesson.guide
                preset = lesson.preset
                practising = lesson
            }
        }
        .alert("Atelier",
               isPresented: Binding(get: { camera.message != nil },
                                    set: { if !$0 { camera.message = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(camera.message ?? "")
        }
    }

    // MARK: Sections

    private var topBar: some View {
        HStack {
            Menu {
                Picker("Format", selection: $camera.captureFormat) {
                    ForEach(camera.availableFormats) { format in
                        Text(format.rawValue).tag(format)
                    }
                }
            } label: {
                Text(camera.captureFormat.rawValue)
                    .font(.footnote.bold())
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(camera.captureFormat == .heif ? Color.white.opacity(0.15) : Color.yellow,
                                in: Capsule())
                    .foregroundStyle(camera.captureFormat == .heif ? Color.white : Color.black)
            }

            Spacer()

            Menu {
                Picker("Guide", selection: $guide) {
                    ForEach(CompositionGuide.allCases) { option in
                        Label(option.rawValue, systemImage: option.symbol).tag(option)
                    }
                }
            } label: {
                Image(systemName: "grid")
                    .font(.title3)
                    .foregroundStyle(guide == .none ? Color.white : Color.yellow)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Composition guide")

            Button {
                showLessons = true
            } label: {
                Image(systemName: "book")
                    .font(.title3)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Lessons")
        }
        .tint(.white)
        .padding(.horizontal)
    }

    private var viewfinder: some View {
        CameraPreview(session: camera.session) { point in
            camera.focus(at: point)
        }
        .aspectRatio(3.0 / 4.0, contentMode: .fit)
        .overlay { GuideOverlay(guide: guide) }
        .overlay(alignment: .top) {
            if let lesson = practising {
                HStack(alignment: .top, spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(lesson.title).font(.caption.bold())
                        Text(lesson.prompt).font(.caption)
                    }
                    Spacer(minLength: 0)
                    Button {
                        practising = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                    }
                    .accessibilityLabel("End lesson")
                }
                .foregroundStyle(.white)
                .padding(10)
                .background(.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 10))
                .padding(8)
            }
        }
        .clipped()
    }

    private var presetStrip: some View {
        VStack(spacing: 6) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Preset.all) { option in
                        Button {
                            preset = option
                        } label: {
                            Text(option.name)
                                .font(.footnote.weight(.semibold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(option == preset ? Color.yellow : Color.white.opacity(0.12),
                                            in: Capsule())
                                .foregroundStyle(option == preset ? Color.black : Color.white)
                        }
                    }
                }
                .padding(.horizontal)
            }
            Text(preset.note)
                .font(.caption)
                .foregroundStyle(.white.opacity(0.6))
        }
    }

    private var bottomBar: some View {
        HStack {
            Group {
                if let thumbnail = camera.lastThumbnail {
                    Image(uiImage: thumbnail)
                        .resizable()
                        .scaledToFill()
                } else {
                    Color.white.opacity(0.1)
                }
            }
            .frame(width: 52, height: 52)
            .clipShape(RoundedRectangle(cornerRadius: 8))

            Spacer()

            Button {
                camera.capture(with: preset)
            } label: {
                ZStack {
                    Circle().stroke(.white, lineWidth: 4).frame(width: 74, height: 74)
                    Circle().fill(.white).frame(width: 60, height: 60)
                        .opacity(camera.isCapturing ? 0.4 : 1)
                }
            }
            .disabled(camera.isCapturing || camera.status != .running)
            .accessibilityLabel("Take photo")

            Spacer()

            Color.clear.frame(width: 52, height: 52)
        }
        .padding(.horizontal, 28)
        .padding(.bottom, 8)
    }

    private func notice(_ title: String, detail: String, showSettings: Bool) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "camera")
                .font(.largeTitle)
            Text(title).font(.headline)
            Text(detail)
                .font(.subheadline)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            if showSettings, let url = URL(string: UIApplication.openSettingsURLString) {
                Button("Open Settings") { UIApplication.shared.open(url) }
                    .buttonStyle(.borderedProminent)
            }
        }
        .foregroundStyle(.white)
        .padding(32)
    }
}
