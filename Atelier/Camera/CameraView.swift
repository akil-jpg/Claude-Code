import SwiftUI
import UIKit

/// What the camera is currently being used for: a lesson or the weekly challenge.
struct Brief: Equatable {
    var title: String
    var prompt: String
    var lessonID: String?
    var isChallenge = false
}

struct CameraView: View {
    @Binding var guide: CompositionGuide
    @Binding var preset: Preset
    @Binding var brief: Brief?
    var onOpenGallery: () -> Void

    @StateObject private var camera = CameraService()
    @StateObject private var level = LevelMonitor()
    @EnvironmentObject private var progress: LessonProgress
    @EnvironmentObject private var challenges: ChallengeStore
    @EnvironmentObject private var presets: PresetStore
    @EnvironmentObject private var library: CaptureLibrary
    @Environment(\.scenePhase) private var scenePhase

    @AppStorage("showHistogram") private var showHistogram = false
    @AppStorage("showZebras") private var showZebras = false
    @AppStorage("showLevel") private var showLevel = true
    @AppStorage("coaching") private var coaching = true

    @State private var aspect: AspectRatio = .fourThree
    @State private var timerSeconds = 0
    @State private var countdown: Int?
    @State private var countdownTask: Task<Void, Never>?
    @State private var showManual = false
    @State private var showEditor = false
    @State private var draft = Preset.natural
    @State private var draftIsSaved = false
    @State private var visibleFeedback: ShotFeedback?

    /// The look on screen: the draft while the preset editor is open.
    private var activeLook: Preset { showEditor ? draft : preset }

    private var previewSettings: PreviewSettings {
        PreviewSettings(recipe: activeLook.recipe,
                        zebras: showZebras,
                        peaking: !camera.manual.autoFocus,
                        coaching: coaching,
                        guide: guide,
                        aspect: aspect)
    }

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
                VStack(spacing: 10) {
                    topBar
                    viewfinder
                    if showManual {
                        ManualControlsView(camera: camera)
                    } else {
                        presetStrip
                    }
                    bottomBar
                }
            }
        }
        .onAppear {
            camera.start()
            level.start()
        }
        .onDisappear {
            camera.stop()
            level.stop()
            cancelCountdown()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { camera.start() } else if phase == .background { camera.stop() }
        }
        .onChange(of: previewSettings, initial: true) { _, settings in
            camera.previewSettings = settings
        }
        .onChange(of: activeLook.exposureBias, initial: true) { _, bias in
            camera.setExposureBias(bias)
        }
        .onChange(of: camera.lastFeedback) { _, feedback in
            guard coaching, let feedback else { return }
            visibleFeedback = feedback
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(6))
                if visibleFeedback == feedback { visibleFeedback = nil }
            }
        }
        .sheet(isPresented: $showEditor) {
            PresetEditorView(draft: $draft,
                             onSave: {
                                 presets.save(draft)
                                 preset = draft
                             },
                             onDelete: draftIsSaved ? {
                                 presets.delete(draft)
                                 preset = .natural
                             } : nil)
                .presentationDetents([.medium, .large])
                .presentationBackgroundInteraction(.enabled(upThrough: .medium))
        }
        .alert("Atelier",
               isPresented: Binding(get: { camera.message != nil },
                                    set: { if !$0 { camera.message = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(camera.message ?? "")
        }
    }

    // MARK: Top bar

    private var topBar: some View {
        HStack(spacing: 4) {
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
            .accessibilityLabel("Capture format")

            Spacer()

            Menu {
                Picker("Shape", selection: $aspect) {
                    ForEach(AspectRatio.allCases) { option in
                        Text(option.rawValue).tag(option)
                    }
                }
            } label: {
                Text(aspect.rawValue)
                    .font(.footnote.bold())
                    .frame(minWidth: 40, minHeight: 44)
            }
            .accessibilityLabel("Aspect ratio")

            Menu {
                Picker("Timer", selection: $timerSeconds) {
                    Text("Off").tag(0)
                    Text("3 seconds").tag(3)
                    Text("10 seconds").tag(10)
                }
            } label: {
                Label(timerSeconds == 0 ? "" : "\(timerSeconds)", systemImage: "timer")
                    .labelStyle(.titleAndIcon)
                    .font(.footnote.bold())
                    .foregroundStyle(timerSeconds == 0 ? Color.white : Color.yellow)
                    .frame(minWidth: 40, minHeight: 44)
            }
            .accessibilityLabel("Self-timer")

            Menu {
                Picker("Guide", selection: $guide) {
                    ForEach(CompositionGuide.allCases) { option in
                        Label(option.rawValue, systemImage: option.symbol).tag(option)
                    }
                }
            } label: {
                Image(systemName: "grid")
                    .foregroundStyle(guide == .none ? Color.white : Color.yellow)
                    .frame(width: 40, height: 44)
            }
            .accessibilityLabel("Composition guide")

            Menu {
                Toggle("Composition coach", isOn: $coaching)
                Toggle("Level line", isOn: $showLevel)
                Toggle("Histogram", isOn: $showHistogram)
                Toggle("Highlight warning", isOn: $showZebras)
            } label: {
                Image(systemName: "slider.horizontal.3")
                    .frame(width: 40, height: 44)
            }
            .accessibilityLabel("Viewfinder aids")
        }
        .tint(.white)
        .padding(.horizontal)
    }

    // MARK: Viewfinder

    private var viewfinder: some View {
        CameraPreview(camera: camera, onShutter: shutter)
            .aspectRatio(3.0 / 4.0, contentMode: .fit)
            .overlay {
                GeometryReader { geo in
                    let crop = aspect.rect(in: CGRect(origin: .zero, size: geo.size))
                    ZStack(alignment: .topLeading) {
                        CropMask(crop: crop)
                            .fill(Color.black.opacity(0.65), style: FillStyle(eoFill: true))
                        ZStack {
                            GuideOverlay(guide: guide)
                            if coaching { CoachMarkers(live: camera.live) }
                            if showLevel { LevelView(level: level) }
                        }
                        .frame(width: crop.width, height: crop.height)
                        .offset(x: crop.minX, y: crop.minY)
                    }
                }
                .allowsHitTesting(false)
            }
            .overlay(alignment: .top) { briefBanner }
            .overlay(alignment: .bottom) {
                VStack(spacing: 6) {
                    if let feedback = visibleFeedback {
                        feedbackCard(feedback)
                    } else if coaching {
                        CoachText(live: camera.live)
                    }
                    HStack(alignment: .bottom) {
                        if showHistogram { HistogramView(live: camera.live) }
                        Spacer(minLength: 0)
                        lensBar
                        Spacer(minLength: 0)
                        if showHistogram { Color.clear.frame(width: 104, height: 1) }
                    }
                }
                .padding(8)
            }
            .overlay {
                if let countdown {
                    Text("\(countdown)")
                        .font(.system(size: 96, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .shadow(radius: 6)
                        .allowsHitTesting(false)
                }
            }
            .clipped()
    }

    @ViewBuilder
    private var briefBanner: some View {
        if let brief {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(brief.title).font(.caption.bold())
                    Text(brief.prompt).font(.caption)
                }
                Spacer(minLength: 0)
                Button {
                    self.brief = nil
                } label: {
                    Image(systemName: "xmark.circle.fill")
                }
                .accessibilityLabel(brief.isChallenge ? "Leave challenge" : "End lesson")
            }
            .foregroundStyle(.white)
            .padding(10)
            .background(.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 10))
            .padding(8)
        }
    }

    private func feedbackCard(_ feedback: ShotFeedback) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            ForEach(feedback.lines, id: \.self) { line in
                Text(line).font(.caption)
            }
        }
        .foregroundStyle(.white)
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.black.opacity(0.7), in: RoundedRectangle(cornerRadius: 10))
        .onTapGesture { visibleFeedback = nil }
    }

    private var lensBar: some View {
        HStack(spacing: 6) {
            Button {
                showManual.toggle()
            } label: {
                Text("M")
                    .font(.footnote.bold())
                    .frame(width: 34, height: 34)
                    .background(showManual ? Color.yellow : Color.black.opacity(0.5), in: Circle())
                    .foregroundStyle(showManual ? Color.black : Color.white)
            }
            .accessibilityLabel("Manual controls")

            if !camera.isFront {
                ForEach(camera.lenses) { lens in
                    let isActive = lens.id == camera.activeLensID
                    Button {
                        camera.selectLens(lens)
                    } label: {
                        Text(isActive && camera.zoom > 1.05 ? String(format: "%.1f×", camera.zoom) : lens.label)
                            .font(.footnote.bold())
                            .frame(minWidth: 34, minHeight: 34)
                            .padding(.horizontal, 4)
                            .background(Color.black.opacity(0.5), in: Capsule())
                            .foregroundStyle(isActive ? Color.yellow : Color.white)
                    }
                }
            }
        }
    }

    // MARK: Presets

    private var presetStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(presets.all) { option in
                    Button {
                        preset = option
                    } label: {
                        Text(option.name)
                            .font(.footnote.weight(.semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(option.id == preset.id ? Color.yellow : Color.white.opacity(0.12),
                                        in: Capsule())
                            .foregroundStyle(option.id == preset.id ? Color.black : Color.white)
                    }
                    .contextMenu {
                        if option.isCustom {
                            Button {
                                edit(option)
                            } label: {
                                Label("Edit or share", systemImage: "slider.horizontal.3")
                            }
                            Button(role: .destructive) {
                                presets.delete(option)
                                if preset.id == option.id { preset = .natural }
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }
                }

                Button {
                    draft = Preset(id: "custom-" + UUID().uuidString,
                                   name: "My Look",
                                   note: "Custom preset",
                                   exposureBias: preset.exposureBias,
                                   recipe: preset.recipe,
                                   isCustom: true)
                    draftIsSaved = false
                    showEditor = true
                } label: {
                    Image(systemName: "plus")
                        .font(.footnote.weight(.bold))
                        .padding(8)
                        .background(Color.white.opacity(0.12), in: Circle())
                        .foregroundStyle(.white)
                }
                .accessibilityLabel("New custom preset")
            }
            .padding(.horizontal)
        }
    }

    private func edit(_ option: Preset) {
        preset = option
        draft = option
        draftIsSaved = true
        showEditor = true
    }

    // MARK: Bottom bar

    private var bottomBar: some View {
        HStack {
            Button(action: onOpenGallery) {
                Group {
                    if let latest = library.records.first, let thumbnail = library.thumbnail(for: latest) {
                        Image(uiImage: thumbnail)
                            .resizable()
                            .scaledToFill()
                    } else {
                        Color.white.opacity(0.1)
                    }
                }
                .frame(width: 52, height: 52)
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            .accessibilityLabel("Open gallery")

            Spacer()

            Button(action: shutter) {
                ZStack {
                    Circle().stroke(.white, lineWidth: 4).frame(width: 74, height: 74)
                    Circle().fill(countdown == nil ? Color.white : Color.red).frame(width: 60, height: 60)
                        .opacity(camera.isCapturing ? 0.4 : 1)
                }
            }
            .disabled(camera.isCapturing || camera.status != .running)
            .accessibilityLabel(countdown == nil ? "Take photo" : "Cancel timer")

            Spacer()

            Button {
                camera.flipCamera()
            } label: {
                Image(systemName: "arrow.triangle.2.circlepath.camera")
                    .font(.title2)
                    .foregroundStyle(.white)
                    .frame(width: 52, height: 52)
            }
            .accessibilityLabel("Switch between front and back camera")
        }
        .padding(.horizontal, 28)
        .padding(.bottom, 6)
    }

    // MARK: Shutter

    /// Starts the timer if one is set, cancels a running timer, or shoots.
    private func shutter() {
        if countdown != nil {
            cancelCountdown()
            return
        }
        guard timerSeconds > 0 else {
            takePhoto()
            return
        }
        let seconds = timerSeconds
        countdownTask = Task { @MainActor in
            for remaining in stride(from: seconds, to: 0, by: -1) {
                countdown = remaining
                try? await Task.sleep(for: .seconds(1))
                if Task.isCancelled { return }
            }
            countdown = nil
            takePhoto()
        }
    }

    private func cancelCountdown() {
        countdownTask?.cancel()
        countdownTask = nil
        countdown = nil
    }

    private func takePhoto() {
        guard camera.status == .running, !camera.isCapturing else { return }
        camera.capture(CaptureRequest(preset: activeLook,
                                      aspect: aspect,
                                      guide: guide,
                                      tilt: level.isFlat ? nil : level.tilt,
                                      briefTitle: brief?.title,
                                      wantsFeedback: coaching))
        if let lessonID = brief?.lessonID { progress.markPractised(lessonID) }
        if brief?.isChallenge == true { challenges.recordShot() }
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
