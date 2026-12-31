import CoreMotion
import SwiftUI

/// Reports how far the phone is from level, for the horizon line.
final class LevelMonitor: ObservableObject {
    /// Degrees away from the nearest upright or sideways position.
    /// Positive means the phone is rotated clockwise.
    @Published private(set) var tilt: Double = 0
    /// True when the phone points at the floor or ceiling, where tilt is meaningless.
    @Published private(set) var isFlat = false

    private let motion = CMMotionManager()

    func start() {
        guard motion.isDeviceMotionAvailable, !motion.isDeviceMotionActive else { return }
        motion.deviceMotionUpdateInterval = 1.0 / 20.0
        motion.startDeviceMotionUpdates(to: .main) { [weak self] data, _ in
            guard let self, let gravity = data?.gravity else { return }
            let flat = abs(gravity.z) > 0.9
            if flat != self.isFlat { self.isFlat = flat }
            guard !flat else { return }
            let angle = atan2(gravity.x, -gravity.y) * 180 / .pi
            let value = angle - (angle / 90).rounded() * 90
            if abs(value - self.tilt) > 0.2 { self.tilt = value }
        }
    }

    func stop() {
        motion.stopDeviceMotionUpdates()
    }
}

/// A horizon line that stays level with the world and turns yellow when the phone is straight.
struct LevelView: View {
    @ObservedObject var level: LevelMonitor

    var body: some View {
        let isLevel = abs(level.tilt) < 1
        Rectangle()
            .fill(isLevel ? Color.yellow : Color.white.opacity(0.8))
            .frame(width: 120, height: isLevel ? 2 : 1)
            .rotationEffect(.degrees(-level.tilt))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .opacity(level.isFlat ? 0 : 1)
            .accessibilityHidden(true)
    }
}
