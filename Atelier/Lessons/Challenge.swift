import Foundation

/// A weekly assignment: a brief and a number of photos to make for it.
struct Challenge: Identifiable, Hashable {
    let id: String
    let title: String
    let brief: String
    /// Coaching line shown over the viewfinder.
    let prompt: String
    let target: Int
    let guide: CompositionGuide
    let preset: Preset

    static let all: [Challenge] = [
        Challenge(id: "shadow", title: "Only Shadows",
                  brief: "Make three photographs where a shadow is the subject, not the thing casting it.",
                  prompt: "Find a shadow and make it the subject.",
                  target: 3, guide: .diagonals, preset: .noir),
        Challenge(id: "one-colour", title: "One Colour",
                  brief: "Pick a single colour and make three frames where it dominates everything else.",
                  prompt: "Fill the frame with one colour.",
                  target: 3, guide: .thirds, preset: .natural),
        Challenge(id: "ten-steps", title: "Ten Steps From Home",
                  brief: "Three photographs, all taken within ten steps of your front door. Look harder at the familiar.",
                  prompt: "Stay within ten steps of home.",
                  target: 3, guide: .phi, preset: .mutedFilm),
        Challenge(id: "small", title: "Small in the Frame",
                  brief: "Three pictures where the subject takes up less than a tenth of the frame.",
                  prompt: "Keep the subject tiny and the space wide.",
                  target: 3, guide: .thirds, preset: .highKey),
        Challenge(id: "last-light", title: "Last Light",
                  brief: "Three photographs in the hour before sunset. Turn on golden hour alerts so you do not miss it.",
                  prompt: "Shoot side-lit, in the last hour of sun.",
                  target: 3, guide: .phi, preset: .goldenHour),
        Challenge(id: "centre", title: "Dead Centre",
                  brief: "Three perfectly symmetrical frames. Line them up until nothing is off.",
                  prompt: "Centre the scene exactly on the cross.",
                  target: 3, guide: .center, preset: .lowKey),
    ]
}

/// Tracks this week's challenge, photos taken for it and the weekly streak.
final class ChallengeStore: ObservableObject {
    @Published private(set) var shotsThisWeek = 0
    @Published private(set) var completedWeeks: Set<Int> = []

    private let defaults: UserDefaults
    private let weekKey = "challengeWeek"
    private let shotsKey = "challengeShots"
    private let completedKey = "challengeCompletedWeeks"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        completedWeeks = Set((defaults.array(forKey: completedKey) as? [Int]) ?? [])
        if defaults.integer(forKey: weekKey) == Self.weekNumber() {
            shotsThisWeek = defaults.integer(forKey: shotsKey)
        }
    }

    /// Weeks since 1970, starting on Mondays (UTC).
    static func weekNumber(for date: Date = Date()) -> Int {
        let days = Int(floor(date.timeIntervalSince1970 / 86_400))
        // 1 January 1970 was a Thursday; the first Monday was day 4.
        return Int(floor(Double(days - 4) / 7.0))
    }

    var current: Challenge {
        let all = Challenge.all
        let index = ((Self.weekNumber() % all.count) + all.count) % all.count
        return all[index]
    }

    var isCurrentComplete: Bool {
        completedWeeks.contains(Self.weekNumber())
    }

    /// Consecutive completed weeks, counting this week if done, otherwise up to last week.
    var streak: Int {
        var week = Self.weekNumber()
        if !completedWeeks.contains(week) { week -= 1 }
        var count = 0
        while completedWeeks.contains(week) {
            count += 1
            week -= 1
        }
        return count
    }

    /// Call when a photo is taken for the current challenge.
    func recordShot() {
        let week = Self.weekNumber()
        if defaults.integer(forKey: weekKey) != week {
            shotsThisWeek = 0
        }
        shotsThisWeek += 1
        defaults.set(week, forKey: weekKey)
        defaults.set(shotsThisWeek, forKey: shotsKey)
        if shotsThisWeek >= current.target, !completedWeeks.contains(week) {
            completedWeeks.insert(week)
            defaults.set(Array(completedWeeks).sorted(), forKey: completedKey)
        }
    }
}
