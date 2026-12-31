import UIKit

/// One photo kept inside the app so it can be re-developed later.
struct CaptureRecord: Codable, Identifiable, Hashable {
    let id: String
    let date: Date
    let isRaw: Bool
    /// The untouched capture (DNG or HEIF) in the library folder.
    let fileName: String
    /// The look currently applied.
    var preset: Preset
    var edit: EditSettings
    /// Coaching notes written when the photo was taken.
    var feedback: [String]
    /// Lesson or challenge this was taken for, if any.
    var briefTitle: String?
}

/// The app's own photo store: originals, thumbnails and an index, in Documents/Captures.
final class CaptureLibrary: ObservableObject {
    static let shared = CaptureLibrary()

    @Published private(set) var records: [CaptureRecord] = []

    private let directory: URL
    private let thumbnails = NSCache<NSString, UIImage>()

    private init() {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        directory = documents.appendingPathComponent("Captures", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        if let data = try? Data(contentsOf: indexURL),
           let saved = try? JSONDecoder().decode([CaptureRecord].self, from: data) {
            records = saved
        }
    }

    private var indexURL: URL { directory.appendingPathComponent("index.json") }

    private func thumbnailURL(id: String) -> URL {
        directory.appendingPathComponent(id + ".thumb.jpg")
    }

    func originalURL(for record: CaptureRecord) -> URL {
        directory.appendingPathComponent(record.fileName)
    }

    func thumbnail(for record: CaptureRecord) -> UIImage? {
        if let cached = thumbnails.object(forKey: record.id as NSString) { return cached }
        guard let image = UIImage(contentsOfFile: thumbnailURL(id: record.id).path) else { return nil }
        thumbnails.setObject(image, forKey: record.id as NSString)
        return image
    }

    /// Safe to call from any queue.
    func add(original: Data,
             isRaw: Bool,
             preset: Preset,
             edit: EditSettings,
             feedback: [String],
             briefTitle: String?,
             thumbnail: UIImage?) {
        let id = UUID().uuidString
        let fileName = id + (isRaw ? ".dng" : ".heic")
        do {
            try original.write(to: directory.appendingPathComponent(fileName), options: .atomic)
        } catch {
            return
        }
        writeThumbnail(thumbnail, id: id)
        let record = CaptureRecord(id: id, date: Date(), isRaw: isRaw, fileName: fileName,
                                   preset: preset, edit: edit, feedback: feedback, briefTitle: briefTitle)
        DispatchQueue.main.async {
            self.records.insert(record, at: 0)
            self.saveIndex()
        }
    }

    /// Stores a changed look or crop, and a new thumbnail if one is given.
    func update(_ record: CaptureRecord, thumbnail: UIImage?) {
        guard let index = records.firstIndex(where: { $0.id == record.id }) else { return }
        if let thumbnail {
            writeThumbnail(thumbnail, id: record.id)
        }
        records[index] = record
        saveIndex()
    }

    func delete(_ record: CaptureRecord) {
        try? FileManager.default.removeItem(at: originalURL(for: record))
        try? FileManager.default.removeItem(at: thumbnailURL(id: record.id))
        thumbnails.removeObject(forKey: record.id as NSString)
        records.removeAll { $0.id == record.id }
        saveIndex()
    }

    private func writeThumbnail(_ image: UIImage?, id: String) {
        guard let image else { return }
        // Keep thumbnails small whatever size the caller rendered.
        let side: CGFloat = 360
        let scale = min(1, side / max(image.size.width, image.size.height))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let small = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        if let data = small.jpegData(compressionQuality: 0.8) {
            try? data.write(to: thumbnailURL(id: id), options: .atomic)
        }
        thumbnails.setObject(small, forKey: id as NSString)
    }

    private func saveIndex() {
        if let data = try? JSONEncoder().encode(records) {
            try? data.write(to: indexURL, options: .atomic)
        }
    }
}
