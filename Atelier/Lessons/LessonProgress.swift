import Foundation

/// Remembers which lessons the user has practised, across launches.
final class LessonProgress: ObservableObject {
    @Published private(set) var practised: Set<String>

    private let key = "practisedLessons"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        practised = Set(defaults.stringArray(forKey: key) ?? [])
    }

    func isPractised(_ id: String) -> Bool {
        practised.contains(id)
    }

    func markPractised(_ id: String) {
        guard !practised.contains(id) else { return }
        practised.insert(id)
        save()
    }

    func toggle(_ id: String) {
        if practised.contains(id) {
            practised.remove(id)
        } else {
            practised.insert(id)
        }
        save()
    }

    private func save() {
        defaults.set(Array(practised).sorted(), forKey: key)
    }
}
