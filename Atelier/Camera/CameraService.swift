import AVFoundation
import CoreImage
import UIKit

/// What the shutter records.
enum CaptureFormat: String, CaseIterable, Identifiable {
    case heif = "HEIF"
    /// Unprocessed Bayer sensor data, saved as DNG.
    case raw = "RAW"
    /// Apple ProRAW (linear DNG with Apple's multi-frame processing). Pro models only.
    case proRAW = "ProRAW"

    var id: String { rawValue }
}

/// One of the phone's back cameras.
struct Lens: Identifiable, Hashable {
    let id: String
    let label: String
}

/// Everything the viewfinder needs to draw a frame.
struct PreviewSettings: Hashable {
    var recipe = DevelopRecipe()
    var zebras = false
    var peaking = false
    var coaching = true
    var guide: CompositionGuide = .thirds
    var aspect: AspectRatio = .fourThree
}

/// Hand-set exposure, white balance and focus. Each group can stay automatic.
struct ManualSettings: Equatable {
    var autoExposure = true
    var iso: Float = 100
    /// Shutter time in seconds.
    var shutter: Double = 1.0 / 60.0
    var autoWhiteBalance = true
    /// Kelvin.
    var temperature: Float = 5500
    var autoFocus = true
    /// 0 is nearest, 1 is infinity.
    var lensPosition: Float = 0.5
}

/// What the active lens allows.
struct ManualRanges: Equatable {
    var iso: ClosedRange<Float> = 25...3200
    var shutter: ClosedRange<Double> = (1.0 / 8000.0)...0.5
    var customExposure = false
    var customWhiteBalance = false
    var customFocus = false
}

struct Histogram: Equatable {
    /// Brightness distribution, dark to light, each bar 0...1.
    var bins: [Float] = []
    /// Fraction of the frame at pure black / pure white.
    var shadows: Float = 0
    var highlights: Float = 0
}

/// Fast-changing readouts, kept apart so only small views redraw.
final class LiveAnalysis: ObservableObject {
    @Published var histogram = Histogram()
    @Published var hint: CoachHint?
}

struct CaptureRequest {
    var preset: Preset
    var aspect: AspectRatio
    var guide: CompositionGuide
    /// Degrees off level at the moment of capture, if known.
    var tilt: Double?
    var briefTitle: String?
    var wantsFeedback: Bool
}

struct ShotFeedback: Equatable {
    let id = UUID()
    let lines: [String]
}

/// Owns the capture session: lenses, live preview, manual controls, RAW capture.
final class CameraService: NSObject, ObservableObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    enum Status { case idle, running, denied, unavailable }

    @Published private(set) var status: Status = .idle
    @Published private(set) var availableFormats: [CaptureFormat] = [.heif]
    @Published var captureFormat: CaptureFormat = .heif
    @Published private(set) var lenses: [Lens] = []
    @Published private(set) var activeLensID: String?
    @Published private(set) var isFront = false
    @Published private(set) var zoom: CGFloat = 1
    @Published private(set) var ranges = ManualRanges()
    @Published var manual = ManualSettings() {
        didSet { if manual != oldValue { applyManual(manual) } }
    }
    @Published private(set) var isCapturing = false
    @Published private(set) var lastFeedback: ShotFeedback?
    @Published var message: String?

    let live = LiveAnalysis()

    /// Receives each processed viewfinder frame on the main queue.
    var onFrame: ((CGImage) -> Void)?

    var previewSettings: PreviewSettings {
        get { settingsLock.lock(); defer { settingsLock.unlock() }; return storedSettings }
        set { settingsLock.lock(); storedSettings = newValue; settingsLock.unlock() }
    }

    private let session = AVCaptureSession()
    private let sessionQueue = DispatchQueue(label: "atelier.camera.session")
    private let videoQueue = DispatchQueue(label: "atelier.camera.video", qos: .userInteractive)
    private let processingQueue = DispatchQueue(label: "atelier.camera.processing", qos: .userInitiated)
    private let photoOutput = AVCapturePhotoOutput()
    private let videoOutput = AVCaptureVideoDataOutput()
    private let previewContext = CIContext(options: [.cacheIntermediates: false])
    private let library = CaptureLibrary.shared

    private let settingsLock = NSLock()
    private var storedSettings = PreviewSettings()

    private var devices: [String: AVCaptureDevice] = [:]
    private var frontDevice: AVCaptureDevice?
    private var lastBackLensID: String?
    private var device: AVCaptureDevice?
    private var input: AVCaptureDeviceInput?
    private var rotationCoordinator: AVCaptureDevice.RotationCoordinator?
    private var isConfigured = false
    private var exposureBias: Float = 0
    private var frameIndex = 0
    private var inFlight: [Int64: PhotoCaptureProcessor] = [:]

    // MARK: Lifecycle

    func start() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            configureAndRun()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                guard let self else { return }
                if granted {
                    self.configureAndRun()
                } else {
                    self.onMain { $0.status = .denied }
                }
            }
        default:
            status = .denied
        }
    }

    func stop() {
        sessionQueue.async {
            if self.session.isRunning { self.session.stopRunning() }
        }
    }

    private func configureAndRun() {
        sessionQueue.async {
            if !self.isConfigured {
                guard self.configure() else {
                    self.onMain { $0.status = .unavailable }
                    return
                }
                self.isConfigured = true
            }
            if !self.session.isRunning { self.session.startRunning() }
            self.onMain { $0.status = .running }
        }
    }

    /// Runs on `sessionQueue`.
    private func configure() -> Bool {
        // Single physical cameras only: Bayer RAW is not offered by the
        // virtual dual/triple devices.
        let discovery = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.builtInUltraWideCamera, .builtInWideAngleCamera, .builtInTelephotoCamera],
            mediaType: .video,
            position: .unspecified)

        var found: [Lens] = []
        var wideID: String?
        for candidate in discovery.devices {
            if candidate.position == .front {
                if candidate.deviceType == .builtInWideAngleCamera { frontDevice = candidate }
                continue
            }
            let label: String
            switch candidate.deviceType {
            case .builtInUltraWideCamera: label = "0.5×"
            case .builtInTelephotoCamera: label = "Tele"
            default:
                label = "1×"
                wideID = candidate.uniqueID
            }
            devices[candidate.uniqueID] = candidate
            found.append(Lens(id: candidate.uniqueID, label: label))
        }

        guard let startID = wideID ?? found.first?.id, let startDevice = devices[startID] else {
            return false
        }

        session.beginConfiguration()
        session.sessionPreset = .photo

        videoOutput.videoSettings = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarFullRange,
        ]
        videoOutput.alwaysDiscardsLateVideoFrames = true
        videoOutput.setSampleBufferDelegate(self, queue: videoQueue)

        guard session.canAddOutput(photoOutput), session.canAddOutput(videoOutput) else {
            session.commitConfiguration()
            return false
        }
        session.addOutput(photoOutput)
        session.addOutput(videoOutput)

        let attached = attach(startDevice)
        session.commitConfiguration()
        guard attached else { return false }

        lastBackLensID = startID
        onMain { $0.lenses = found }
        publishDeviceState(preferRaw: true)
        return true
    }

    /// Swaps the session's camera. Call between begin/commitConfiguration on `sessionQueue`.
    private func attach(_ newDevice: AVCaptureDevice) -> Bool {
        guard let newInput = try? AVCaptureDeviceInput(device: newDevice) else { return false }
        let previous = input
        if let previous { session.removeInput(previous) }
        guard session.canAddInput(newInput) else {
            if let previous, session.canAddInput(previous) { session.addInput(previous) }
            return false
        }
        session.addInput(newInput)
        input = newInput
        device = newDevice
        rotationCoordinator = AVCaptureDevice.RotationCoordinator(device: newDevice, previewLayer: nil)

        photoOutput.isAppleProRAWEnabled = photoOutput.isAppleProRAWSupported

        // Deliver upright portrait frames, mirrored for the selfie camera.
        if let connection = videoOutput.connection(with: .video) {
            if connection.isVideoRotationAngleSupported(90) {
                connection.videoRotationAngle = 90
            }
            if connection.isVideoMirroringSupported {
                connection.automaticallyAdjustsVideoMirroring = false
                connection.isVideoMirrored = newDevice.position == .front
            }
        }

        if (try? newDevice.lockForConfiguration()) != nil {
            let bias = min(max(exposureBias, newDevice.minExposureTargetBias), newDevice.maxExposureTargetBias)
            newDevice.setExposureTargetBias(bias, completionHandler: nil)
            newDevice.unlockForConfiguration()
        }
        return true
    }

    /// Publishes formats, ranges and lens state for the current device. Runs on `sessionQueue`.
    private func publishDeviceState(preferRaw: Bool) {
        guard let device else { return }

        var formats: [CaptureFormat] = [.heif]
        let rawTypes = photoOutput.availableRawPhotoPixelFormatTypes
        if rawTypes.contains(where: { AVCapturePhotoOutput.isBayerRAWPixelFormat($0) }) {
            formats.append(.raw)
        }
        if rawTypes.contains(where: { AVCapturePhotoOutput.isAppleProRAWPixelFormat($0) }) {
            formats.append(.proRAW)
        }

        let format = device.activeFormat
        var ranges = ManualRanges()
        ranges.iso = format.minISO...max(format.maxISO, format.minISO)
        let fastest = max(CMTimeGetSeconds(format.minExposureDuration), 1.0 / 8000.0)
        let slowest = max(min(CMTimeGetSeconds(format.maxExposureDuration), 0.5), fastest)
        ranges.shutter = fastest...slowest
        ranges.customExposure = device.isExposureModeSupported(.custom)
        ranges.customWhiteBalance = device.isLockingWhiteBalanceWithCustomDeviceGainsSupported
        ranges.customFocus = device.isLockingFocusWithCustomLensPositionSupported

        let lensID = device.uniqueID
        let front = device.position == .front
        onMain {
            $0.availableFormats = formats
            if preferRaw, formats.contains(.raw) {
                $0.captureFormat = .raw
            } else if !formats.contains($0.captureFormat) {
                $0.captureFormat = formats.last ?? .heif
            }
            $0.ranges = ranges
            $0.manual = ManualSettings()
            $0.activeLensID = front ? nil : lensID
            $0.isFront = front
            $0.zoom = 1
        }
    }

    // MARK: Lenses and zoom

    func selectLens(_ lens: Lens) {
        sessionQueue.async {
            guard let target = self.devices[lens.id] else { return }
            self.switchDevice(to: target)
            self.lastBackLensID = lens.id
        }
    }

    func flipCamera() {
        sessionQueue.async {
            if self.device?.position == .front {
                if let id = self.lastBackLensID, let back = self.devices[id] {
                    self.switchDevice(to: back)
                }
            } else if let front = self.frontDevice {
                self.switchDevice(to: front)
            }
        }
    }

    private func switchDevice(to target: AVCaptureDevice) {
        guard isConfigured, target.uniqueID != device?.uniqueID else { return }
        session.beginConfiguration()
        let attached = attach(target)
        session.commitConfiguration()
        if attached { publishDeviceState(preferRaw: false) }
    }

    func setZoom(_ factor: CGFloat) {
        sessionQueue.async {
            guard let device = self.device, (try? device.lockForConfiguration()) != nil else { return }
            let limit = min(device.activeFormat.videoMaxZoomFactor, 6)
            let clamped = min(max(factor, 1), limit)
            device.videoZoomFactor = clamped
            device.unlockForConfiguration()
            self.onMain { $0.zoom = clamped }
        }
    }

    // MARK: Exposure, focus, manual controls

    /// Exposure compensation in stops, used while exposure is automatic.
    func setExposureBias(_ ev: Float) {
        sessionQueue.async {
            self.exposureBias = ev
            guard let device = self.device, (try? device.lockForConfiguration()) != nil else { return }
            let clamped = min(max(ev, device.minExposureTargetBias), device.maxExposureTargetBias)
            device.setExposureTargetBias(clamped, completionHandler: nil)
            device.unlockForConfiguration()
        }
    }

    /// `point` is in unit coordinates of the upright viewfinder (origin top-left).
    func focus(atUnitPoint point: CGPoint) {
        let manual = self.manual
        sessionQueue.async {
            guard let device = self.device, (try? device.lockForConfiguration()) != nil else { return }
            // The sensor is landscape; the selfie preview is also mirrored.
            let devicePoint = device.position == .front
                ? CGPoint(x: point.y, y: point.x)
                : CGPoint(x: point.y, y: 1 - point.x)
            if manual.autoFocus, device.isFocusPointOfInterestSupported, device.isFocusModeSupported(.autoFocus) {
                device.focusPointOfInterest = devicePoint
                device.focusMode = .autoFocus
            }
            if manual.autoExposure, device.isExposurePointOfInterestSupported,
               device.isExposureModeSupported(.continuousAutoExposure) {
                device.exposurePointOfInterest = devicePoint
                device.exposureMode = .continuousAutoExposure
            }
            device.unlockForConfiguration()
        }
    }

    private func applyManual(_ settings: ManualSettings) {
        sessionQueue.async {
            guard let device = self.device, (try? device.lockForConfiguration()) != nil else { return }
            defer { device.unlockForConfiguration() }

            if settings.autoExposure {
                if device.isExposureModeSupported(.continuousAutoExposure) {
                    device.exposureMode = .continuousAutoExposure
                }
            } else if device.isExposureModeSupported(.custom) {
                let format = device.activeFormat
                let iso = min(max(settings.iso, format.minISO), format.maxISO)
                let seconds = min(max(settings.shutter, CMTimeGetSeconds(format.minExposureDuration)),
                                  CMTimeGetSeconds(format.maxExposureDuration))
                device.setExposureModeCustom(duration: CMTime(seconds: seconds, preferredTimescale: 1_000_000),
                                             iso: iso,
                                             completionHandler: nil)
            }

            if settings.autoWhiteBalance {
                if device.isWhiteBalanceModeSupported(.continuousAutoWhiteBalance) {
                    device.whiteBalanceMode = .continuousAutoWhiteBalance
                }
            } else if device.isLockingWhiteBalanceWithCustomDeviceGainsSupported {
                let target = AVCaptureDevice.WhiteBalanceTemperatureAndTintValues(
                    temperature: settings.temperature, tint: 0)
                var gains = device.deviceWhiteBalanceGains(for: target)
                let limit = device.maxWhiteBalanceGain
                gains.redGain = min(max(gains.redGain, 1), limit)
                gains.greenGain = min(max(gains.greenGain, 1), limit)
                gains.blueGain = min(max(gains.blueGain, 1), limit)
                device.setWhiteBalanceModeLocked(with: gains, completionHandler: nil)
            }

            if settings.autoFocus {
                if device.isFocusModeSupported(.continuousAutoFocus) {
                    device.focusMode = .continuousAutoFocus
                }
            } else if device.isLockingFocusWithCustomLensPositionSupported {
                device.setFocusModeLocked(lensPosition: min(max(settings.lensPosition, 0), 1),
                                          completionHandler: nil)
            }
        }
    }

    // MARK: Live preview

    func captureOutput(_ output: AVCaptureOutput,
                       didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let settings = previewSettings
        frameIndex &+= 1

        let source = CIImage(cvPixelBuffer: pixelBuffer)
        var image = Look.apply(settings.recipe, to: source)
        if settings.peaking {
            image = PreviewEffects.focusPeaking(over: image, source: source)
        }
        if settings.zebras {
            image = PreviewEffects.zebras(over: image, source: source)
        }
        if let frame = previewContext.createCGImage(image, from: source.extent) {
            DispatchQueue.main.async { self.onFrame?(frame) }
        }

        if frameIndex % 6 == 0 {
            let histogram = Self.histogram(of: pixelBuffer)
            DispatchQueue.main.async { self.live.histogram = histogram }
        }

        if frameIndex % 15 == 0 {
            var hint: CoachHint?
            if settings.coaching, let subject = CompositionAnalyzer.subject(in: pixelBuffer) {
                // Express the subject relative to the cropped frame the user sees.
                let width = CGFloat(CVPixelBufferGetWidth(pixelBuffer))
                let height = CGFloat(CVPixelBufferGetHeight(pixelBuffer))
                let crop = settings.aspect.rect(in: CGRect(x: 0, y: 0, width: width, height: height))
                let point = CGPoint(x: (subject.x * width - crop.minX) / crop.width,
                                    y: (subject.y * height - crop.minY) / crop.height)
                if (0...1).contains(point.x), (0...1).contains(point.y) {
                    hint = CompositionAnalyzer.hint(subject: point, guide: settings.guide)
                }
            }
            DispatchQueue.main.async {
                if self.live.hint != hint { self.live.hint = hint }
            }
        }
    }

    /// Brightness histogram read straight from the frame's luma plane.
    private static func histogram(of pixelBuffer: CVPixelBuffer, binCount: Int = 64) -> Histogram {
        CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddressOfPlane(pixelBuffer, 0) else { return Histogram() }

        let width = CVPixelBufferGetWidthOfPlane(pixelBuffer, 0)
        let height = CVPixelBufferGetHeightOfPlane(pixelBuffer, 0)
        let rowBytes = CVPixelBufferGetBytesPerRowOfPlane(pixelBuffer, 0)
        let pixels = base.assumingMemoryBound(to: UInt8.self)

        var counts = [Int](repeating: 0, count: binCount)
        var black = 0, white = 0, total = 0
        var y = 0
        while y < height {
            var x = 0
            while x < width {
                let value = Int(pixels[y * rowBytes + x])
                counts[value * binCount / 256] += 1
                if value <= 2 { black += 1 }
                if value >= 253 { white += 1 }
                total += 1
                x += 8
            }
            y += 8
        }
        guard total > 0 else { return Histogram() }
        let peak = Float(max(counts.max() ?? 1, 1))
        return Histogram(bins: counts.map { Float($0) / peak },
                         shadows: Float(black) / Float(total),
                         highlights: Float(white) / Float(total))
    }

    // MARK: Capture

    func capture(_ request: CaptureRequest) {
        guard status == .running, !isCapturing else { return }
        isCapturing = true
        let format = captureFormat
        let histogram = live.histogram

        sessionQueue.async {
            guard let device = self.device else {
                self.onMain { $0.isCapturing = false }
                return
            }

            // Bayer RAW cannot be captured while digitally zoomed.
            if format == .raw, device.videoZoomFactor != 1, (try? device.lockForConfiguration()) != nil {
                device.videoZoomFactor = 1
                device.unlockForConfiguration()
                self.onMain { $0.zoom = 1 }
            }

            let settings: AVCapturePhotoSettings
            if let rawType = self.rawPixelFormat(for: format) {
                settings = AVCapturePhotoSettings(rawPixelFormatType: rawType)
            } else if self.photoOutput.availablePhotoCodecTypes.contains(.hevc) {
                settings = AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.hevc])
            } else {
                settings = AVCapturePhotoSettings()
            }

            if let connection = self.photoOutput.connection(with: .video),
               let angle = self.rotationCoordinator?.videoRotationAngleForHorizonLevelCapture,
               connection.isVideoRotationAngleSupported(angle) {
                connection.videoRotationAngle = angle
            }

            let id = settings.uniqueID
            let processor = PhotoCaptureProcessor { [weak self] data, isRaw, error in
                guard let self else { return }
                self.sessionQueue.async { self.inFlight[id] = nil }
                self.processingQueue.async {
                    self.finish(data: data, isRaw: isRaw, error: error, request: request, histogram: histogram)
                }
            }
            self.inFlight[id] = processor
            self.photoOutput.capturePhoto(with: settings, delegate: processor)
        }
    }

    private func rawPixelFormat(for format: CaptureFormat) -> OSType? {
        photoOutput.availableRawPhotoPixelFormatTypes.first { type in
            switch format {
            case .heif: return false
            case .raw: return AVCapturePhotoOutput.isBayerRAWPixelFormat(type)
            case .proRAW: return AVCapturePhotoOutput.isAppleProRAWPixelFormat(type)
            }
        }
    }

    /// Runs on `processingQueue`: develop, critique, keep in the gallery, save to Photos.
    private func finish(data: Data?, isRaw: Bool, error: Error?, request: CaptureRequest, histogram: Histogram) {
        guard let data else {
            onMain {
                $0.isCapturing = false
                $0.message = error?.localizedDescription ?? "The photo could not be captured."
            }
            return
        }

        let developer = Developer.shared
        let edit = EditSettings(aspect: request.aspect, straighten: 0)
        let developed = developer.develop(data: data, isRaw: isRaw, recipe: request.preset.recipe, edit: edit)
        let thumbnail = developer.thumbnail(from: developed ?? data)

        var feedback: [String] = []
        if request.wantsFeedback, let image = thumbnail?.cgImage {
            feedback = CompositionAnalyzer.critique(image: image,
                                                    guide: request.guide,
                                                    tilt: request.tilt,
                                                    highlights: histogram.highlights,
                                                    shadows: histogram.shadows)
        }

        library.add(original: data, isRaw: isRaw, preset: request.preset, edit: edit,
                    feedback: feedback, briefTitle: request.briefTitle, thumbnail: thumbnail)

        onMain {
            $0.isCapturing = false
            if !feedback.isEmpty { $0.lastFeedback = ShotFeedback(lines: feedback) }
        }

        PhotoSaver.save(photo: developed ?? data, rawOriginal: (developed != nil && isRaw) ? data : nil) { [weak self] problem in
            if let problem {
                self?.onMain { $0.message = problem }
            }
        }
    }

    private func onMain(_ update: @escaping (CameraService) -> Void) {
        DispatchQueue.main.async { update(self) }
    }
}

/// One instance per shot; AVFoundation does not retain its delegate.
private final class PhotoCaptureProcessor: NSObject, AVCapturePhotoCaptureDelegate {
    private let completion: (Data?, Bool, Error?) -> Void
    private var data: Data?
    private var isRaw = false

    init(completion: @escaping (Data?, Bool, Error?) -> Void) {
        self.completion = completion
    }

    func photoOutput(_ output: AVCapturePhotoOutput,
                     didFinishProcessingPhoto photo: AVCapturePhoto,
                     error: Error?) {
        guard error == nil else { return }
        data = photo.fileDataRepresentation()
        isRaw = photo.isRawPhoto
    }

    func photoOutput(_ output: AVCapturePhotoOutput,
                     didFinishCaptureFor resolvedSettings: AVCaptureResolvedPhotoSettings,
                     error: Error?) {
        completion(data, isRaw, error)
    }
}
