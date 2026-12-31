import SwiftUI

/// Shutter speed, ISO, white balance and focus by hand.
struct ManualControlsView: View {
    @ObservedObject var camera: CameraService
    @State private var panel: Panel = .exposure

    enum Panel: String, CaseIterable, Identifiable {
        case exposure = "Exposure"
        case whiteBalance = "White Balance"
        case focus = "Focus"
        var id: String { rawValue }
    }

    var body: some View {
        VStack(spacing: 8) {
            Picker("Control", selection: $panel) {
                ForEach(Panel.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)

            switch panel {
            case .exposure: exposure
            case .whiteBalance: whiteBalance
            case .focus: focus
            }
        }
        .font(.footnote)
        .foregroundStyle(.white)
        .padding(.horizontal)
    }

    @ViewBuilder
    private var exposure: some View {
        if camera.ranges.customExposure {
            HStack(spacing: 10) {
                autoToggle($camera.manual.autoExposure)
                VStack(spacing: 2) {
                    row("Shutter", value: shutterLabel) {
                        Slider(value: shutterStops,
                               in: log2(camera.ranges.shutter.lowerBound)...log2(camera.ranges.shutter.upperBound))
                    }
                    row("ISO", value: String(format: "%.0f", camera.manual.iso)) {
                        Slider(value: $camera.manual.iso, in: camera.ranges.iso)
                    }
                }
                .disabled(camera.manual.autoExposure)
                .opacity(camera.manual.autoExposure ? 0.4 : 1)
            }
        } else {
            unsupported
        }
    }

    @ViewBuilder
    private var whiteBalance: some View {
        if camera.ranges.customWhiteBalance {
            HStack(spacing: 10) {
                autoToggle($camera.manual.autoWhiteBalance)
                row("Kelvin", value: String(format: "%.0f K", camera.manual.temperature)) {
                    Slider(value: $camera.manual.temperature, in: 2500...9000)
                }
                .disabled(camera.manual.autoWhiteBalance)
                .opacity(camera.manual.autoWhiteBalance ? 0.4 : 1)
            }
        } else {
            unsupported
        }
    }

    @ViewBuilder
    private var focus: some View {
        if camera.ranges.customFocus {
            HStack(spacing: 10) {
                autoToggle($camera.manual.autoFocus)
                row("Near", value: "Far") {
                    Slider(value: $camera.manual.lensPosition, in: 0...1)
                }
                .disabled(camera.manual.autoFocus)
                .opacity(camera.manual.autoFocus ? 0.4 : 1)
            }
        } else {
            unsupported
        }
    }

    private var unsupported: some View {
        Text("Not available on this lens.")
            .foregroundStyle(.white.opacity(0.6))
            .frame(maxWidth: .infinity, minHeight: 44)
    }

    private func autoToggle(_ isOn: Binding<Bool>) -> some View {
        Toggle("Auto", isOn: isOn)
            .toggleStyle(.button)
            .tint(.yellow)
    }

    private func row<Control: View>(_ title: String, value: String, @ViewBuilder control: () -> Control) -> some View {
        HStack(spacing: 8) {
            Text(title).frame(width: 52, alignment: .leading)
            control()
            Text(value)
                .monospacedDigit()
                .frame(width: 58, alignment: .trailing)
        }
    }

    /// The shutter slider works in stops so each step doubles the time.
    private var shutterStops: Binding<Double> {
        Binding(get: { log2(camera.manual.shutter) },
                set: { camera.manual.shutter = pow(2, $0) })
    }

    private var shutterLabel: String {
        let seconds = camera.manual.shutter
        if seconds >= 1 { return String(format: "%.1fs", seconds) }
        return "1/\(Int((1 / seconds).rounded()))"
    }
}
