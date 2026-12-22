import Foundation

/// The savings goal and the takeaway diary. Three amounts are kept apart: money the person says they
/// have put aside, money they say they spent, and an estimate from skipped takeaways.
struct Savings: Codable, Equatable {
    /// The price of each takeaway avoided, by the day it was avoided. One a day at most,
    /// so opening Deliveroo five times in an evening still counts once.
    private(set) var avoided: [Date: Double] = [:]
    /// The first day of the streak.
    private(set) var since: Date?

    /// Avoided days whose money has since been put aside.
    private var settled: Set<Date> = []
    /// Newest last.
    private(set) var putAside: [Entry] = []
    private(set) var spent: [Entry] = []
    var goal = Goal()

    struct Goal: Codable, Equatable {
        var name = ""
        /// Always typed by the person. Nothing is suggested.
        var target = 0.0
        /// One of `GoalPicture.presets`, or `GoalPicture.own` for the person's photo.
        var picture = ""
        /// Money put aside before this belongs to an earlier goal.
        var started: Date?

        var isSet: Bool { target > 0 }
    }

    struct Entry: Codable, Equatable, Identifiable {
        var id = UUID()
        var date: Date
        var amount: Double
    }

    /// Every skipped takeaway, put aside or not.
    var total: Double { avoided.values.reduce(0, +) }

    /// Avoided takeaways whose money hasn't been put aside yet, oldest first.
    private var unsettled: [(day: Date, price: Double)] {
        avoided.filter { !settled.contains($0.key) }.sorted { $0.key < $1.key }.map { ($0.key, $0.value) }
    }

    var waitingCount: Int { unsettled.count }
    var waiting: Double { unsettled.reduce(0) { $0 + $1.price } }

    var totalPutAside: Double {
        putAside.filter { entry in goal.started.map { entry.date >= $0 } ?? true }.reduce(0) { $0 + $1.amount }
    }
    var toGo: Double { max(0, goal.target - totalPutAside) }

    /// How much of the goal is really there, from 0 to 1. Estimates never count.
    var progress: Double { goal.target > 0 ? min(1, totalPutAside / goal.target) : 0 }

    func spent(inMonthOf now: Date) -> Double {
        spent.filter { TrustedTime.calendar.isDate($0.date, equalTo: now, toGranularity: .month) }.reduce(0) { $0 + $1.amount }
    }

    /// Records money the person has moved, and ticks off as many avoided takeaways as it covers.
    mutating func putAside(_ amount: Double, at now: Date) {
        guard amount > 0 else { return }
        putAside.append(Entry(date: now, amount: amount))
        var left = amount
        for skipped in unsettled {
            guard skipped.price <= left + 0.005 else { break }
            settled.insert(skipped.day)
            left -= skipped.price
        }
    }

    mutating func remove(_ entry: Entry) {
        putAside.removeAll { $0.id == entry.id }
        spent.removeAll { $0.id == entry.id }
    }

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

    /// Whether a skipped takeaway is already counted for that day.
    func counted(_ date: Date) -> Bool { avoided[Self.day(date)] != nil }

    /// Takes out a skipped takeaway that was added by mistake.
    mutating func uncount(_ day: Date) {
        avoided[day] = nil
        settled.remove(day)
    }

    func takeaways(inMonthOf date: Date) -> Int {
        spent.filter { TrustedTime.calendar.isDate($0.date, equalTo: date, toGranularity: .month) }.count
    }

    /// Records a takeaway, starts the streak again, and takes back anything counted today.
    mutating func hadTakeaway(_ now: Date, cost: Double) {
        if cost > 0 { spent.append(Entry(date: now, amount: cost)) }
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
