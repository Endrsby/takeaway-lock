import Foundation

/// What the person wants to remember when they're hungry.
struct Plan: Codable, Equatable {
    var reason = ""
    var meals = ["", "", ""]
    var nudges = true
    /// Minutes after midnight, or nil for an hour before the block starts.
    var chosenTime: Int?

    var trimmedReason: String { reason.trimmingCharacters(in: .whitespacesAndNewlines) }
    var realMeals: [String] {
        meals.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
    }

    /// The time on `day`, or on the first blocked day of the week if that is left out.
    func nudgeTime(for schedule: Schedule, on day: Int? = nil) -> Int {
        let day = day ?? [2, 3, 4, 5, 6, 7, 1].first(where: schedule.days.contains) ?? 2
        return chosenTime ?? max(0, schedule.hours(on: day).start - 60)
    }

    /// The weekly times to nudge at: once on each day a block starts.
    func nudgeTimes(for schedule: Schedule) -> [DateComponents] {
        guard nudges else { return [] }
        return schedule.days.sorted().map { day in
            let time = nudgeTime(for: schedule, on: day)
            return DateComponents(timeZone: TrustedTime.calendar.timeZone, hour: time / 60, minute: time % 60, weekday: day)
        }
    }

    var nudgeText: String {
        if !realMeals.isEmpty { return "You could have \(realMeals.formatted(.list(type: .or).locale(Locale(identifier: "en_GB"))))." }
        return "Decide now, before you're starving."
    }
}

extension Plan {
    private static let key = "plan"

    static func load() -> Plan {
        guard let data = UserDefaults.standard.data(forKey: key) else { return Plan() }
        return (try? JSONDecoder().decode(Plan.self, from: data)) ?? Plan()
    }

    func save() {
        if let data = try? JSONEncoder().encode(self) {
            UserDefaults.standard.set(data, forKey: Self.key)
        }
    }
}
