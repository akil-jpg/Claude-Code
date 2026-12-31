import CoreImage
import SwiftUI
import UIKit

/// Review one photo: change its look, straighten, crop, read feedback, export.
struct PhotoDetailView: View {
    @State private var record: CaptureRecord
    @State private var base: CIImage?
    @State private var rendered: UIImage?
    @State private var isExporting = false
    @State private var note: String?
    @State private var confirmDelete = false
    @EnvironmentObject private var library: CaptureLibrary
    @EnvironmentObject private var presets: PresetStore
    @Environment(\.dismiss) private var dismiss

    init(record: CaptureRecord) {
        _record = State(initialValue: record)
    }

    private struct RenderKey: Hashable {
        var recipe: DevelopRecipe
        var edit: EditSettings
        var hasBase: Bool
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                photo
                presetStrip
                geometryControls
                feedback
            }
            .padding(.bottom)
        }
        .navigationTitle(record.date.formatted(date: .abbreviated, time: .shortened))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    export()
                } label: {
                    if isExporting {
                        ProgressView()
                    } else {
                        Image(systemName: "square.and.arrow.down")
                    }
                }
                .disabled(isExporting)
                .accessibilityLabel("Save a copy to Photos")

                Button(role: .destructive) {
                    confirmDelete = true
                } label: {
                    Image(systemName: "trash")
                }
                .accessibilityLabel("Delete")
            }
        }
        .confirmationDialog("Delete this photo from Atelier?",
                            isPresented: $confirmDelete,
                            titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                library.delete(record)
                dismiss()
            }
        } message: {
            Text("Copies already saved to Photos are not affected.")
        }
        .alert("Atelier",
               isPresented: Binding(get: { note != nil }, set: { if !$0 { note = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(note ?? "")
        }
        .task {
            let url = library.originalURL(for: record)
            let isRaw = record.isRaw
            base = await Task.detached(priority: .userInitiated) { () -> CIImage? in
                Developer.shared.loadBase(url: url, isRaw: isRaw, scale: 0.25)
            }.value
        }
        .task(id: RenderKey(recipe: record.preset.recipe, edit: record.edit, hasBase: base != nil)) {
            guard let base else { return }
            let recipe = record.preset.recipe
            let edit = record.edit
            let image = await Task.detached(priority: .userInitiated) { () -> UIImage? in
                Developer.shared.previewImage(base: base, recipe: recipe, edit: edit)
            }.value
            if !Task.isCancelled, let image { rendered = image }
        }
        .onDisappear {
            library.update(record, thumbnail: rendered)
        }
    }

    // MARK: Sections

    private var photo: some View {
        Group {
            if let rendered {
                Image(uiImage: rendered)
                    .resizable()
                    .scaledToFit()
            } else {
                Color.gray.opacity(0.15)
                    .aspectRatio(3.0 / 4.0, contentMode: .fit)
                    .overlay { ProgressView() }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var presetStrip: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Look").font(.headline).padding(.horizontal)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(presets.all) { option in
                        Button {
                            record.preset = option
                        } label: {
                            Text(option.name)
                                .font(.footnote.weight(.semibold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(option.id == record.preset.id ? Color.yellow : Color.white.opacity(0.12),
                                            in: Capsule())
                                .foregroundStyle(option.id == record.preset.id ? Color.black : Color.white)
                        }
                    }
                }
                .padding(.horizontal)
            }
            if record.isRaw {
                Text("Looks are re-developed from the original RAW, so switching loses no quality.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal)
            }
        }
    }

    private var geometryControls: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Crop & Straighten").font(.headline)
            Picker("Shape", selection: $record.edit.aspect) {
                ForEach(AspectRatio.allCases) { aspect in
                    Text(aspect.rawValue).tag(aspect)
                }
            }
            .pickerStyle(.segmented)

            HStack {
                Image(systemName: "level")
                Slider(value: $record.edit.straighten, in: -10...10, step: 0.1)
                Text(String(format: "%+.1f°", record.edit.straighten))
                    .font(.footnote.monospacedDigit())
                    .frame(width: 52, alignment: .trailing)
                Button("Reset") { record.edit.straighten = 0 }
                    .font(.footnote)
                    .disabled(record.edit.straighten == 0)
            }
        }
        .padding(.horizontal)
    }

    @ViewBuilder
    private var feedback: some View {
        if !record.feedback.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text(record.briefTitle.map { "Feedback · \($0)" } ?? "Feedback")
                    .font(.headline)
                ForEach(record.feedback, id: \.self) { line in
                    Text(line)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal)
        }
    }

    // MARK: Export

    private func export() {
        isExporting = true
        let url = library.originalURL(for: record)
        let snapshot = record
        Task.detached(priority: .userInitiated) {
            let developed = (try? Data(contentsOf: url)).flatMap {
                Developer.shared.develop(data: $0, isRaw: snapshot.isRaw,
                                         recipe: snapshot.preset.recipe, edit: snapshot.edit)
            }
            guard let developed else {
                await MainActor.run {
                    isExporting = false
                    note = "This photo could not be developed."
                }
                return
            }
            PhotoSaver.save(photo: developed, rawOriginal: nil) { error in
                DispatchQueue.main.async {
                    isExporting = false
                    note = error ?? "A copy with this look was saved to Photos."
                }
            }
        }
    }
}
