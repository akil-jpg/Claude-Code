import SwiftUI

/// The Learn tab: the weekly challenge, every lesson by topic, and golden hour alerts.
struct LearnView: View {
    /// Called when the user chooses to shoot for a lesson or challenge.
    var onStart: (Brief, CompositionGuide, Preset) -> Void
    @EnvironmentObject private var progress: LessonProgress
    @EnvironmentObject private var challenges: ChallengeStore
    @EnvironmentObject private var goldenHour: GoldenHourAlerts

    var body: some View {
        NavigationStack {
            List {
                Section("This week's challenge") {
                    challengeCard
                }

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

                Section {
                    Toggle("Golden hour alerts", isOn: Binding(get: { goldenHour.isEnabled },
                                                                set: { goldenHour.setEnabled($0) }))
                    if let next = goldenHour.nextGoldenHour {
                        LabeledContent("Next golden hour",
                                       value: next.formatted(.dateTime.weekday(.abbreviated).hour().minute()))
                    }
                    if let problem = goldenHour.problem {
                        Text(problem)
                            .font(.footnote)
                            .foregroundStyle(.orange)
                    }
                } header: {
                    Text("Light")
                } footer: {
                    Text("A notification an hour before sunset where you are. Your location stays on this phone.")
                }
            }
            .navigationTitle("Learn")
            .navigationDestination(for: Lesson.self) { lesson in
                LessonDetailView(lesson: lesson) {
                    onStart(Brief(title: lesson.title, prompt: lesson.prompt, lessonID: lesson.id),
                            lesson.guide, lesson.preset)
                }
            }
        }
    }

    private var challengeCard: some View {
        let challenge = challenges.current
        let done = min(challenges.shotsThisWeek, challenge.target)
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(challenge.title).font(.title3.bold())
                Spacer()
                if challenges.streak > 0 {
                    Label("\(challenges.streak) week streak", systemImage: "flame.fill")
                        .font(.caption.bold())
                        .foregroundStyle(.orange)
                }
            }
            Text(challenge.brief)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            ProgressView(value: Double(done), total: Double(challenge.target))
            Text(challenges.isCurrentComplete
                 ? "Complete. A new challenge arrives on Monday."
                 : "\(done) of \(challenge.target) photos")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Button {
                onStart(Brief(title: challenge.title, prompt: challenge.prompt, lessonID: nil, isChallenge: true),
                        challenge.guide, challenge.preset)
            } label: {
                Label(challenges.isCurrentComplete ? "Shoot more" : "Shoot for the challenge", systemImage: "camera")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .foregroundStyle(.black)
        }
        .padding(.vertical, 4)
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
