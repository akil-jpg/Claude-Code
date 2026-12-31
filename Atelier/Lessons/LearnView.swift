import SwiftUI

/// The Learn tab: every lesson, grouped by topic, with progress.
struct LearnView: View {
    /// Called when the user chooses to practise a lesson in the camera.
    var onPractice: (Lesson) -> Void
    @EnvironmentObject private var progress: LessonProgress

    var body: some View {
        NavigationStack {
            List {
                Section {
                    progressSummary
                }

                ForEach(LessonCategory.allCases) { category in
                    let lessons = Lesson.all.filter { $0.category == category }
                    if !lessons.isEmpty {
                        Section {
                            ForEach(lessons) { lesson in
                                NavigationLink(value: lesson) {
                                    LessonRow(lesson: lesson, isPractised: progress.isPractised(lesson.id))
                                }
                            }
                        } header: {
                            Text(category.rawValue)
                        } footer: {
                            Text(category.summary)
                        }
                    }
                }
            }
            .navigationTitle("Learn")
            .navigationDestination(for: Lesson.self) { lesson in
                LessonDetailView(lesson: lesson) { onPractice(lesson) }
            }
        }
    }

    private var progressSummary: some View {
        let total = Lesson.all.count
        let done = Lesson.all.filter { progress.isPractised($0.id) }.count
        return VStack(alignment: .leading, spacing: 8) {
            Text("\(done) of \(total) lessons practised")
                .font(.headline)
            ProgressView(value: Double(done), total: Double(total))
            Text("Open a lesson, then take a photo with it to tick it off.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }
}

private struct LessonRow: View {
    let lesson: Lesson
    let isPractised: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: lesson.symbol)
                .font(.title3)
                .frame(width: 32)
                .foregroundStyle(.yellow)
            VStack(alignment: .leading, spacing: 2) {
                Text(lesson.title).font(.headline)
                Text(lesson.tagline).font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            if isPractised {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                    .accessibilityLabel("Practised")
            }
        }
        .padding(.vertical, 4)
    }
}

struct LessonDetailView: View {
    let lesson: Lesson
    var onPractice: () -> Void
    @EnvironmentObject private var progress: LessonProgress

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(lesson.tagline)
                    .font(.title3.weight(.semibold))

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
                    Label(lesson.guide == .none ? "No guide" : lesson.guide.rawValue,
                          systemImage: lesson.guide.symbol)
                    Label("\(lesson.preset.name) preset", systemImage: "camera.filters")
                }
                .foregroundStyle(.secondary)

                Button(action: onPractice) {
                    Label("Practise in Camera", systemImage: "camera")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .foregroundStyle(.black)

                Button {
                    progress.toggle(lesson.id)
                } label: {
                    Label(progress.isPractised(lesson.id) ? "Practised" : "Mark as practised",
                          systemImage: progress.isPractised(lesson.id) ? "checkmark.circle.fill" : "circle")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
            }
            .padding()
        }
        .navigationTitle(lesson.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
