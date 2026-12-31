import CoreImage
import CoreImage.CIFilterBuiltins
import SwiftUI
import UIKit

/// Adjust, name, share and delete a custom preset. The camera shows the
/// draft live behind this sheet.
struct PresetEditorView: View {
    @Binding var draft: Preset
    var onSave: () -> Void
    var onDelete: (() -> Void)?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") {
                    TextField("Name", text: $draft.name)
                }

                Section("Look") {
                    slider("Exposure", value: $draft.exposureBias, range: -2...2, format: "%+.1f EV")
                    slider("Warmth", value: $draft.recipe.warmth, range: -1500...1500, format: "%+.0f K")
                    slider("Contrast", value: $draft.recipe.contrast, range: 0.5...1.5, format: "%.2f")
                    slider("Saturation", value: $draft.recipe.saturation, range: 0...1.5, format: "%.2f")
                    slider("Vignette", value: $draft.recipe.vignette, range: 0...2, format: "%.1f")
                }

                if let url = PresetStore.shareURL(for: draft) {
                    Section {
                        if let code = QRCode.image(for: url.absoluteString) {
                            Image(uiImage: code)
                                .interpolation(.none)
                                .resizable()
                                .scaledToFit()
                                .frame(height: 160)
                                .frame(maxWidth: .infinity)
                        }
                        ShareLink(item: url) {
                            Label("Share preset link", systemImage: "square.and.arrow.up")
                        }
                    } header: {
                        Text("Share")
                    } footer: {
                        Text("Anyone with Atelier can scan this code or open the link to add this preset.")
                    }
                }

                if let onDelete {
                    Section {
                        Button("Delete preset", role: .destructive) {
                            onDelete()
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle("Custom Preset")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave()
                        dismiss()
                    }
                    .disabled(draft.name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }

    private func slider(_ title: String, value: Binding<Float>, range: ClosedRange<Float>, format: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(title)
                Spacer()
                Text(String(format: format, value.wrappedValue))
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Slider(value: value, in: range)
        }
    }
}

enum QRCode {
    static func image(for text: String) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 8, y: 8)),
              let cgImage = CIContext().createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }
}
