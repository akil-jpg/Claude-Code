import SwiftUI

/// Every photo taken with the app, newest first.
struct GalleryView: View {
    @EnvironmentObject private var library: CaptureLibrary

    private let columns = [GridItem(.adaptive(minimum: 110), spacing: 2)]

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 2) {
                    ForEach(library.records) { record in
                        NavigationLink(value: record.id) {
                            Color.gray.opacity(0.2)
                                .aspectRatio(1, contentMode: .fit)
                                .overlay {
                                    if let image = library.thumbnail(for: record) {
                                        Image(uiImage: image)
                                            .resizable()
                                            .scaledToFill()
                                    }
                                }
                                .clipped()
                                .overlay(alignment: .bottomTrailing) {
                                    if record.isRaw {
                                        Text("RAW")
                                            .font(.caption2.bold())
                                            .padding(.horizontal, 4)
                                            .padding(.vertical, 2)
                                            .background(.black.opacity(0.6), in: Capsule())
                                            .foregroundStyle(.white)
                                            .padding(4)
                                    }
                                }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .navigationTitle("Gallery")
            .navigationDestination(for: String.self) { id in
                if let record = library.records.first(where: { $0.id == id }) {
                    PhotoDetailView(record: record)
                }
            }
            .overlay {
                if library.records.isEmpty {
                    ContentUnavailableView("No photos yet",
                                           systemImage: "photo.on.rectangle",
                                           description: Text("Photos you take in Atelier appear here, ready to re-develop."))
                }
            }
        }
    }
}
