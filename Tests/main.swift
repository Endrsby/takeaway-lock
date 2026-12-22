import Foundation

// Run with: swiftc Sources/{Schedule,TrustedTime,Timelock,HiddenCode}.swift Tests/main.swift -o /tmp/t && /tmp/t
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

// The hidden passcode: what gets typed must leave exactly the real digits, and never submit early.
for _ in 0..<5000 {
    let code = Typing.randomCode()
    let keys = Typing.keys(for: code)
    var typed: [Int] = []
    for (index, key) in keys.enumerated() {
        switch key {
        case .digit(let digit): typed.append(digit)
        case .delete: typed.removeLast()
        }
        if typed.count == 4, index < keys.count - 1 { print("FAIL submitted early: \(keys)"); exit(1) }
    }
    if typed != code || keys.count != 10 { print("FAIL typing: \(code) \(keys)"); exit(1) }
}
print("ok typing")

// Timelock, with real keys from drand.
let timelock = try Timelock(scripts: URL(filePath: "Resources"))
let started = Date.now
let past = try await timelock.lock("Screen Time passcode: 0427", until: real.addingTimeInterval(-120))
print("locking took \(Date.now.timeIntervalSince(started)) s")
let opened = try await timelock.unlock(past)
print("both took \(Date.now.timeIntervalSince(started)) s")
guard opened == "Screen Time passcode: 0427" else { print("FAIL unlock: \(opened)"); exit(1) }
print("ok unlock with a live key")
let later = real.addingTimeInterval(3600)
let future = try await timelock.lock("secret", until: later)
let opens = try await timelock.opens(future)
guard opens >= later, opens < later.addingTimeInterval(10) else { print("FAIL opens: \(opens)"); exit(1) }
if let early = try? await timelock.unlock(future) { print("FAIL opened early: \(early)"); exit(1) }
print("ok stays locked")
if (try? await timelock.opens("nonsense")) != nil { print("FAIL accepted nonsense"); exit(1) }
print("ok rejects nonsense")
