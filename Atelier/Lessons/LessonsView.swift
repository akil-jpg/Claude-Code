import SwiftUI

struct LessonsView: View {
    /// Called when the user chooses to practise a lesson in the camera.
    var onPractice: (Lesson) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(Lesson.all) { lesson in
                NavigationLink(value: lesson) {
                    Label {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(lesson.title).font(.headline)
                            Text(lesson.tagline).font(.subheadline).foregroundStyle(.secondary)
                        }
                    } icon: {
                        Image(systemName: lesson.symbol)
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle("Lessons")
            .navigationDestination(for: Lesson.self) { lesson in
                LessonDetailView(lesson: lesson) {
                    onPractice(lesson)
                    dismiss()
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }
}

struct LessonDetailView: View {
    let lesson: Lesson
    var onPractice: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(lesson.idea)
                    .font(.body)

                VStack(alignment: .leading, spacing: 12) {
                    Text("Try this").font(.headline)
                    ForEach(Array(lesson.steps.enumerated()), id: \.offset) { index, step in
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Text("\(index + 1)")
                                .font(.subheadline.monospacedDigit().bold())
                                .foregroundStyle(.secondary)
                            Text(step)
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Set up for you").font(.headline)
                    Label(lesson.guide.rawValue, systemImage: lesson.guide.symbol)
                    Label("\(lesson.preset.name) preset", systemImage: "camera.filters")
                }
                .foregroundStyle(.secondary)

                Button(action: onPractice) {
                    Label("Practise in Camera", systemImage: "camera")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
            .padding()
        }
        .navigationTitle(lesson.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
