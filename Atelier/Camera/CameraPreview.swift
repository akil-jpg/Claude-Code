import AVKit
import SwiftUI
import UIKit

/// Live viewfinder. Shows the frames the camera service has already styled
/// with the current preset, and forwards taps, pinches and hardware shutter presses.
struct CameraPreview: UIViewRepresentable {
    let camera: CameraService
    var onShutter: () -> Void

    func makeUIView(context: Context) -> FrameView {
        let view = FrameView()
        let camera = self.camera
        camera.onFrame = { [weak view] frame in
            view?.layer.contents = frame
        }
        view.onTap = { point in
            camera.focus(atUnitPoint: point)
        }
        var zoomAtStart: CGFloat = 1
        view.onPinch = { scale, began in
            if began { zoomAtStart = camera.zoom }
            camera.setZoom(zoomAtStart * scale)
        }
        view.onShutter = onShutter
        return view
    }

    func updateUIView(_ view: FrameView, context: Context) {
        view.onShutter = onShutter
    }
}

final class FrameView: UIView {
    /// Tap position in unit coordinates, origin top-left.
    var onTap: ((CGPoint) -> Void)?
    /// Pinch scale, and whether the gesture has just begun.
    var onPinch: ((CGFloat, Bool) -> Void)?
    /// Volume buttons or Camera Control pressed while the app is open.
    var onShutter: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .black
        layer.contentsGravity = .resizeAspect
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(handleTap(_:))))
        addGestureRecognizer(UIPinchGestureRecognizer(target: self, action: #selector(handlePinch(_:))))
        if #available(iOS 17.2, *) {
            addInteraction(AVCaptureEventInteraction(handler: { [weak self] event in
                if event.phase == .ended { self?.onShutter?() }
            }))
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not used")
    }

    @objc private func handleTap(_ recognizer: UITapGestureRecognizer) {
        guard bounds.width > 0, bounds.height > 0 else { return }
        let point = recognizer.location(in: self)
        onTap?(CGPoint(x: point.x / bounds.width, y: point.y / bounds.height))
    }

    @objc private func handlePinch(_ recognizer: UIPinchGestureRecognizer) {
        guard recognizer.state == .began || recognizer.state == .changed else { return }
        onPinch?(recognizer.scale, recognizer.state == .began)
    }
}
