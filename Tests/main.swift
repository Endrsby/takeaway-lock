import Foundation

// Run with: swiftc Sources/Schedule.swift Sources/TrustedTime.swift Tests/main.swift -o /tmp/t && /tmp/t
var calendar = Calendar(identifier: .gregorian)
calendar.timeZone = TimeZone(identifier: "Europe/London")!
func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
    calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
}
func check(_ name: String, _ got: Date?, _ want: Date?) {
    guard got == want else { print("FAIL \(name): \(String(describing: got))"); exit(1) }
    print("ok \(name)")
}
// 21 December 2026 is a Monday (weekday 2).
let evening = Schedule(days: [2], start: 18 * 60, end: 23 * 60)
check("before", evening.blockedUntil(at(21, 17, 59), calendar: calendar), nil)
check("at start", evening.blockedUntil(at(21, 18), calendar: calendar), at(21, 23))
check("at end", evening.blockedUntil(at(21, 23), calendar: calendar), nil)
check("other day", evening.blockedUntil(at(22, 19), calendar: calendar), nil)
let overnight = Schedule(days: [2], start: 22 * 60, end: 2 * 60)
check("overnight, same day", overnight.blockedUntil(at(21, 23), calendar: calendar), at(22, 2))
check("overnight, next morning", overnight.blockedUntil(at(22, 1), calendar: calendar), at(22, 2))
check("overnight, morning before", overnight.blockedUntil(at(21, 1), calendar: calendar), nil)
check("no days", Schedule(days: [], start: 0, end: 0).blockedUntil(at(21, 12), calendar: calendar), nil)
check("server date", TrustedTime.parse("Tue, 22 Dec 2026 11:03:44 GMT"), at(22, 11, 3).addingTimeInterval(44))
check("bad server date", TrustedTime.parse("nonsense"), nil)
let summer = calendar.date(from: DateComponents(year: 2026, month: 7, day: 6, hour: 18, minute: 30))!
check("summer time", evening.blockedUntil(summer), calendar.date(byAdding: .minute, value: 270, to: summer))
let real = await TrustedTime.shared.now()
guard let real, abs(real.timeIntervalSinceNow) < 60 else { print("FAIL real time: \(String(describing: real))"); exit(1) }
print("ok real time")
