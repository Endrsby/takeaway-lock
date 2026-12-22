import Foundation

/// The days and hours when delivery apps are blocked.
struct Schedule: Codable, Equatable {
    /// Calendar weekdays (1 = Sunday ... 7 = Saturday) on which a block starts.
    var days: Set<Int> = Set(1...7)
    /// Minutes after midnight.
    var start = 18 * 60
    /// Minutes after midnight. At or before `start` means the block ends the next day.
    var end = 23 * 60

    /// When the current block ends, or nil if nothing is blocked at `now`.
    func blockedUntil(_ now: Date, calendar: Calendar = TrustedTime.calendar) -> Date? {
        let today = calendar.startOfDay(for: now)
        var latest: Date?
        // A block that started yesterday can still be running.
        for offset in [-1, 0] {
            guard let day = calendar.date(byAdding: .day, value: offset, to: today),
                  days.contains(calendar.component(.weekday, from: day)),
                  let from = Self.time(start, on: day, calendar),
                  let endDay = calendar.date(byAdding: .day, value: end <= start ? 1 : 0, to: day),
                  let until = Self.time(end, on: endDay, calendar),
                  from <= now, now < until
            else { continue }
            latest = max(latest ?? until, until)
        }
        return latest
    }

    private static func time(_ minutes: Int, on day: Date, _ calendar: Calendar) -> Date? {
        calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: day)
    }
}

extension Schedule {
    private static let key = "schedule"

    static func load() -> Schedule {
        guard let data = UserDefaults.standard.data(forKey: key),
              let saved = try? JSONDecoder().decode(Schedule.self, from: data)
        else { return Schedule() }
        return saved
    }

    func save() {
        if let data = try? JSONEncoder().encode(self) {
            UserDefaults.standard.set(data, forKey: Self.key)
        }
    }
}
