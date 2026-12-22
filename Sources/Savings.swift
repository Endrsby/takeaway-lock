import Foundation

/// Takeaways avoided and days without one. An estimate: it can't see what is actually ordered.
struct Savings: Codable, Equatable {
    /// The price of each takeaway avoided, by the day it was avoided. One a day at most,
    /// so opening Deliveroo five times in an evening still counts once.
    private(set) var avoided: [Date: Double] = [:]
    /// The first day of the streak.
    private(set) var since: Date?

    var total: Double { avoided.values.reduce(0, +) }

    func days(_ now: Date) -> Int {
        guard let since else { return 0 }
        return max(0, TrustedTime.calendar.dateComponents([.day], from: since, to: Self.day(now)).day ?? 0)
    }

    mutating func start(_ now: Date) {
        if since == nil { since = Self.day(now) }
    }

    mutating func avoid(_ now: Date, price: Double) {
        start(now)
        let day = Self.day(now)
        if avoided[day] == nil { avoided[day] = price }
    }

    /// Starts the streak again, and takes back anything counted today.
    mutating func hadTakeaway(_ now: Date) {
        since = Self.day(now)
        avoided[Self.day(now)] = nil
    }

    /// A day runs from 5 AM, so one late evening isn't counted as two.
    private static func day(_ now: Date) -> Date {
        TrustedTime.calendar.startOfDay(for: now.addingTimeInterval(-5 * 3600))
    }
}

extension Savings {
    private static let key = "savings"

    static func load() -> Savings {
        guard let data = UserDefaults.standard.data(forKey: key) else { return Savings() }
        return (try? JSONDecoder().decode(Savings.self, from: data)) ?? Savings()
    }

    func save() {
        if let data = try? JSONEncoder().encode(self) {
            UserDefaults.standard.set(data, forKey: Self.key)
        }
    }
}
