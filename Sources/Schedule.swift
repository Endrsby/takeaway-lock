import Foundation

/// The days and hours when delivery apps are blocked.
struct Schedule: Codable, Equatable {
    /// Calendar weekdays (1 = Sunday ... 7 = Saturday) on which a block starts.
    var days: Set<Int> = Set(1...7)
    /// Minutes after midnight.
    var start = 18 * 60
    /// Minutes after midnight. At or before `start` means the block ends the next day.
    var end = 23 * 60
    /// Days with their own hours instead of `start` and `end`. Optional so that hours saved before 2.0 still load.
    var own: [Int: Hours]?

    struct Hours: Codable, Equatable {
        /// Minutes after midnight. An `end` at or before `start` is on the next day.
        var start: Int
        var end: Int

        var length: Int { end <= start ? end + 1440 - start : end - start }
        var text: String {
            let time = { (minutes: Int) in String(format: "%02d:%02d", minutes / 60, minutes % 60) }
            return "\(time(start)) to \(time(end))"
        }
    }

    /// The hours of the block that starts on `day`, whether or not that day is chosen.
    func hours(on day: Int) -> Hours { own?[day] ?? Hours(start: start, end: end) }

    /// Turns separate hours for each day on, starting from the shared ones, or off.
    var separate: Bool {
        get { own != nil }
        set { own = newValue ? Dictionary(uniqueKeysWithValues: (1...7).map { ($0, hours(on: $0)) }) : nil }
    }

    /// Whether both block the same minutes, however they are written down.
    func matches(_ other: Schedule) -> Bool { days == other.days && days.allSatisfy { hours(on: $0) == other.hours(on: $0) } }

    /// When the current block ends, or nil if nothing is blocked at `now`.
    func blockedUntil(_ now: Date, calendar: Calendar = TrustedTime.calendar) -> Date? {
        let today = calendar.startOfDay(for: now)
        var latest: Date?
        // A block that started yesterday can still be running.
        for offset in [-1, 0] {
            guard let day = calendar.date(byAdding: .day, value: offset, to: today) else { continue }
            let weekday = calendar.component(.weekday, from: day)
            let hours = self.hours(on: weekday)
            guard days.contains(weekday),
                  let from = Self.time(hours.start, on: day, calendar),
                  let endDay = calendar.date(byAdding: .day, value: hours.end <= hours.start ? 1 : 0, to: day),
                  let until = Self.time(hours.end, on: endDay, calendar),
                  from <= now, now < until
            else { continue }
            latest = max(latest ?? until, until)
        }
        return latest
    }

    /// For example "Every day, 23:00 to 06:00".
    var summary: String {
        guard !days.isEmpty else { return "No days chosen" }
        let names = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
        let which = switch days {
        case Set(1...7): "Every day"
        case Set(2...6): "Weekdays"
        case [1, 7]: "Weekends"
        default: [2, 3, 4, 5, 6, 7, 1].filter(days.contains).map { names[$0 - 1] }.joined(separator: ", ")
        }
        let times = days.map(hours(on:))
        guard let first = times.first, times.allSatisfy({ $0 == first }) else { return "\(which), different hours" }
        return "\(which), \(first.text)"
    }

    /// Whether every minute `other` blocks is blocked by this one too.
    func covers(_ other: Schedule) -> Bool {
        other.minutes.isSubset(of: minutes)
    }

    /// Every blocked minute of a week, counted from the start of Sunday.
    private var minutes: Set<Int> {
        Set(days.flatMap { day in
            let hours = self.hours(on: day)
            return (0..<hours.length).map { ((day - 1) * 1440 + hours.start + $0) % 10080 }
        })
    }

    private static func time(_ minutes: Int, on day: Date, _ calendar: Calendar) -> Date? {
        calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: day)
    }
}

/// The hours in force. Added hours count straight away; removed ones stay for a day.
/// All times passed in must be the real time, so a clock change can't skip the wait.
struct Rules: Codable, Equatable {
    struct Rule: Codable, Equatable {
        var schedule: Schedule
        /// When it stops applying, or nil if it is the current choice.
        var expires: Date?
    }

    static let wait: TimeInterval = 24 * 3600

    private(set) var all: [Rule]
    /// Whether hours have ever been chosen. Until then there is nothing to wait for.
    private(set) var chosen: Bool

    init(_ schedule: Schedule = Schedule(), chosen: Bool = false) {
        all = [Rule(schedule: schedule)]
        self.chosen = chosen
    }

    /// The latest choice, shown for editing.
    var current: Schedule { all.last?.schedule ?? Schedule() }

    /// When the last of the removed hours goes, or nil if none are waiting.
    func removedHoursEnd(_ now: Date) -> Date? {
        all.compactMap(\.expires).filter { $0 > now }.max()
    }

    func blockedUntil(_ now: Date, calendar: Calendar = TrustedTime.calendar) -> Date? {
        var end: Date?
        // One rule can start before another ends, so look again from each end found.
        for _ in 0..<20 {
            let from = end ?? now
            let next = all.compactMap { rule -> Date? in
                guard rule.expires.map({ from < $0 }) ?? true,
                      let until = rule.schedule.blockedUntil(from, calendar: calendar) else { return nil }
                return min(until, rule.expires ?? until)
            }.max()
            guard let next else { break }
            end = next
        }
        return end
    }

    /// Whether switching to `schedule` would leave any hours waiting to be removed.
    func removesHours(_ schedule: Schedule) -> Bool {
        chosen && all.contains { $0.expires == nil && !schedule.covers($0.schedule) }
    }

    mutating func choose(_ schedule: Schedule, at now: Date) {
        if chosen {
            all = all.compactMap { rule in
                if let expires = rule.expires, expires <= now { return nil }
                if schedule.covers(rule.schedule) { return nil }
                return Rule(schedule: rule.schedule, expires: rule.expires ?? now.addingTimeInterval(Self.wait))
            }
        } else {
            all = []
        }
        all.append(Rule(schedule: schedule))
        chosen = true
    }
}

extension Rules {
    private static let key = "rules"

    static func load() -> Rules {
        let defaults = UserDefaults.standard
        if let data = defaults.data(forKey: key), let saved = try? JSONDecoder().decode(Rules.self, from: data) {
            return saved
        }
        // Hours saved by version 1.4 and earlier.
        if let data = defaults.data(forKey: "schedule"), let old = try? JSONDecoder().decode(Schedule.self, from: data) {
            return Rules(old, chosen: true)
        }
        return Rules()
    }

    func save() {
        if let data = try? JSONEncoder().encode(self) {
            UserDefaults.standard.set(data, forKey: Self.key)
        }
    }
}
