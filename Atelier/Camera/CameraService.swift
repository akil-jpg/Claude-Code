import AVFoundation
import Photos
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

/// Owns the capture session: configuration, RAW capture, developing and saving.
final class CameraService: NSObject, ObservableObject {
    enum Status { case idle, running, denied, unavailable }

    @Published private(set) var status: Status = .idle
    @Published private(set) var availableFormats: [CaptureFormat] = [.heif]
    @Published var captureFormat: CaptureFormat = .heif
    @Published private(set) var isCapturing = false
    @Published private(set) var lastThumbnail: UIImage?
    @Published var message: String?

    let session = AVCaptureSession()

    private let sessionQueue = DispatchQueue(label: "atelier.camera.session")
    private let processingQueue = DispatchQueue(label: "atelier.camera.processing", qos: .userInitiated)
    private let photoOutput = AVCapturePhotoOutput()
    private let developer = Developer()
    private var device: AVCaptureDevice?
    private var rotationCoordinator: AVCaptureDevice.RotationCoordinator?
    private var isConfigured = false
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
        // Bayer RAW is only offered by single physical cameras, not the
        // virtual dual/triple devices, so use the wide-angle camera directly.
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
              let input = try? AVCaptureDeviceInput(device: device) else {
            return false
        }

        session.beginConfiguration()
        session.sessionPreset = .photo
        guard session.canAddInput(input), session.canAddOutput(photoOutput) else {
            session.commitConfiguration()
            return false
        }
        session.addInput(input)
        session.addOutput(photoOutput)
        if photoOutput.isAppleProRAWSupported {
            photoOutput.isAppleProRAWEnabled = true
        }
        session.commitConfiguration()

        self.device = device
        self.rotationCoordinator = AVCaptureDevice.RotationCoordinator(device: device, previewLayer: nil)

        var formats: [CaptureFormat] = [.heif]
        let rawTypes = photoOutput.availableRawPhotoPixelFormatTypes
        if rawTypes.contains(where: { AVCapturePhotoOutput.isBayerRAWPixelFormat($0) }) {
            formats.append(.raw)
        }
        if rawTypes.contains(where: { AVCapturePhotoOutput.isAppleProRAWPixelFormat($0) }) {
            formats.append(.proRAW)
        }
        onMain {
            $0.availableFormats = formats
            $0.captureFormat = formats.contains(.raw) ? .raw : (formats.last ?? .heif)
        }
        return true
    }

    // MARK: Controls

    /// Exposure compensation in stops. Visible live in the preview.
    func setExposureBias(_ ev: Float) {
        sessionQueue.async {
            guard let device = self.device, (try? device.lockForConfiguration()) != nil else { return }
            let clamped = min(max(ev, device.minExposureTargetBias), device.maxExposureTargetBias)
            device.setExposureTargetBias(clamped, completionHandler: nil)
            device.unlockForConfiguration()
        }
    }

    /// `point` is in capture-device coordinates (0...1, from the preview layer).
    func focus(at point: CGPoint) {
        sessionQueue.async {
            guard let device = self.device, (try? device.lockForConfiguration()) != nil else { return }
            if device.isFocusPointOfInterestSupported, device.isFocusModeSupported(.autoFocus) {
                device.focusPointOfInterest = point
                device.focusMode = .autoFocus
            }
            if device.isExposurePointOfInterestSupported, device.isExposureModeSupported(.continuousAutoExposure) {
                device.exposurePointOfInterest = point
                device.exposureMode = .continuousAutoExposure
            }
            device.unlockForConfiguration()
        }
    }

    // MARK: Capture

    func capture(with preset: Preset) {
        guard status == .running, !isCapturing else { return }
        isCapturing = true
        let format = captureFormat

        sessionQueue.async {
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
                    self.finish(data: data, isRaw: isRaw, error: error, recipe: preset.recipe)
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

    /// Runs on `processingQueue`: develop the capture with the preset, then save.
    private func finish(data: Data?, isRaw: Bool, error: Error?, recipe: DevelopRecipe) {
        guard let data else {
            onMain {
                $0.isCapturing = false
                $0.message = error?.localizedDescription ?? "The photo could not be captured."
            }
            return
        }

        let developed = developer.develop(data: data, isRaw: isRaw, recipe: recipe)
        let thumbnail = developer.thumbnail(from: developed ?? data)
        onMain {
            $0.isCapturing = false
            if let thumbnail { $0.lastThumbnail = thumbnail }
        }
        save(developed: developed, original: data, originalIsRaw: isRaw)
    }

    /// Saves the developed image as the visible photo. When the capture was
    /// RAW, the untouched DNG rides along as the asset's alternate resource,
    /// so Photos (and Lightroom etc.) see a RAW + rendered pair.
    private func save(developed: Data?, original: Data, originalIsRaw: Bool) {
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { [weak self] status in
            guard status == .authorized || status == .limited else {
                self?.onMain { $0.message = "Allow Photos access in Settings to save your pictures." }
                return
            }
            PHPhotoLibrary.shared().performChanges({
                let request = PHAssetCreationRequest.forAsset()
                if let developed {
                    request.addResource(with: .photo, data: developed, options: nil)
                    if originalIsRaw {
                        let options = PHAssetResourceCreationOptions()
                        options.uniformTypeIdentifier = "com.adobe.raw-image"
                        request.addResource(with: .alternatePhoto, data: original, options: options)
                    }
                } else {
                    request.addResource(with: .photo, data: original, options: nil)
                }
            }, completionHandler: { success, error in
                if !success {
                    self?.onMain { $0.message = error?.localizedDescription ?? "The photo could not be saved." }
                }
            })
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
