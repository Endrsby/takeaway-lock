import Foundation

// Run with: swiftc Sources/{Schedule,TrustedTime,Timelock,HiddenCode,Savings,Prices,UsualOrder,Diary,Plan,Reminders}.swift Tests/main.swift -o /tmp/t && /tmp/t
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

// Changing hours: added ones count at once, removed ones stay for 24 hours of real time.
let monday = at(21, 17)
var rules = Rules(evening)
rules.choose(Schedule(days: evening.days, start: 19 * 60, end: evening.end), at: monday)
check("first choice is instant", rules.blockedUntil(at(21, 18, 30)), nil)
rules = Rules(evening, chosen: true)
rules.choose(Schedule(days: evening.days, start: 17 * 60, end: evening.end), at: monday)
check("added hour is instant", rules.blockedUntil(monday), at(21, 23))
guard rules.all.count == 1 else { print("FAIL wider hours should replace the old ones"); exit(1) }
rules = Rules(evening, chosen: true)
rules.choose(Schedule(days: [], start: evening.start, end: evening.end), at: monday)
check("removed hours stay", rules.blockedUntil(at(21, 20)), at(21, 23))
check("removed hours go", rules.blockedUntil(at(22, 18, 30)), nil)
// Asking again must not restart or shorten the wait.
rules.choose(Schedule(days: [], start: 60, end: 120), at: at(21, 22))
check("asking again keeps the wait", rules.blockedUntil(at(21, 22, 30)), at(21, 23))
rules.choose(evening, at: at(21, 23, 30))
guard rules.all == Rules(evening).all else { print("FAIL putting hours back: \(rules.all)"); exit(1) }
// Adding then removing can't be used to clear hours early.
rules = Rules(evening, chosen: true)
rules.choose(Schedule(days: evening.days, start: 17 * 60, end: evening.end), at: monday)
rules.choose(Schedule(days: [], start: 60, end: 120), at: monday)
check("no way round", rules.blockedUntil(at(21, 20)), at(21, 23))
// Moving hours blocks both sets until the wait ends.
rules = Rules(evening, chosen: true)
rules.choose(Schedule(days: evening.days, start: 22 * 60, end: 2 * 60), at: monday)
check("moved hours join up", rules.blockedUntil(at(21, 18)), at(22, 2))

// Different hours on each day. Monday 11:00 to 06:00, Tuesday 18:00 to 23:00.
var separate = Schedule(days: [2, 3], start: 11 * 60, end: 6 * 60)
let shared = separate
separate.separate = true
guard separate.matches(shared), separate.covers(shared), shared.covers(separate) else { print("FAIL turning separate hours on changed them"); exit(1) }
separate.own?[3] = .init(start: 18 * 60, end: 23 * 60)
check("separate, first day", separate.blockedUntil(at(21, 11), calendar: calendar), at(22, 6))
check("separate, overnight", separate.blockedUntil(at(22, 5, 59), calendar: calendar), at(22, 6))
check("separate, gap", separate.blockedUntil(at(22, 12), calendar: calendar), nil)
check("separate, second day", separate.blockedUntil(at(22, 18), calendar: calendar), at(22, 23))
check("separate, day off", separate.blockedUntil(at(23, 12), calendar: calendar), nil)
guard separate.summary == "Mon, Tue, different hours", !separate.matches(shared) else { print("FAIL separate summary: \(separate.summary)"); exit(1) }
rules = Rules(shared, chosen: true)
guard rules.removesHours(separate) else { print("FAIL shorter Tuesday should count as removing"); exit(1) }
rules.choose(separate, at: at(22, 8))
check("separate, removed hours stay", rules.blockedUntil(at(22, 12)), at(23, 6))
check("separate, removed hours go", rules.blockedUntil(at(29, 12)), nil)
let saved = try JSONDecoder().decode(Schedule.self, from: JSONEncoder().encode(separate))
let older = try JSONDecoder().decode(Schedule.self, from: Data(#"{"days":[2,3],"start":660,"end":360}"#.utf8))
guard saved == separate, older == shared else { print("FAIL saved hours: \(saved) \(older)"); exit(1) }
guard Plan().nudgeTimes(for: separate).map(\.hour) == [10, 17] else { print("FAIL separate nudge"); exit(1) }
print("ok separate hours")

// The browser: delivery sites are recognised, and typing either opens an address or searches.
for site in ["https://deliveroo.co.uk/menu", "https://www.ubereats.com/gb", "https://www.just-eat.co.uk", "https://deliveroo-co-uk.translate.goog/", "https://www.uber.com/gb/en/eats/"] {
    guard WebSites.isDelivery(URL(string: site)) else { print("FAIL \(site) should be shut"); exit(1) }
}
for site in ["https://www.google.com/search?q=deliveroo", "https://www.bbc.co.uk/food", "https://www.uber.com/gb/en/ride/", "about:blank"] {
    guard !WebSites.isDelivery(URL(string: site)) else { print("FAIL \(site) should open"); exit(1) }
}
for (typed, want) in [("bbc.co.uk", "https://bbc.co.uk"), (" https://a.com/b ", "https://a.com/b"), ("easy pasta", "https://www.google.com/search?q=easy%20pasta"), ("1+1", "https://www.google.com/search?q=1%2B1"), ("weather", "https://www.google.com/search?q=weather")] {
    guard WebSites.url(typed: typed)?.absoluteString == want else { print("FAIL typed \(typed): \(String(describing: WebSites.url(typed: typed)))"); exit(1) }
}
guard WebSites.url(typed: "  ") == nil else { print("FAIL nothing typed"); exit(1) }
print("ok browser")

// Savings
var savings = Savings()
savings.start(at(21, 12))
for minute in 0..<5 { savings.avoid(at(21, 19, minute), price: 10) }
savings.avoid(at(22, 1), price: 10)
guard savings.total == 10 else { print("FAIL one evening counted as \(savings.total)"); exit(1) }
savings.avoid(at(22, 19), price: 12)
guard savings.total == 22, savings.days(at(23, 12)) == 2 else { print("FAIL savings: \(savings)"); exit(1) }
savings.hadTakeaway(at(22, 21), cost: 15)
guard savings.total == 10, savings.days(at(23, 12)) == 1 else { print("FAIL had a takeaway: \(savings)"); exit(1) }
print("ok savings")

// The goal: only money put aside counts, and it ticks off skipped takeaways it covers.
savings = Savings()
savings.goal = .init(name: "A weekend away", target: 100)
for day in 21...23 { savings.avoid(at(day, 19), price: 12) }
guard savings.progress == 0, savings.waiting == 36, savings.waitingCount == 3 else { print("FAIL estimate counted: \(savings)"); exit(1) }
var mistaken = savings
mistaken.uncount(mistaken.avoided.keys.max()!)
guard mistaken.waiting == 24, !mistaken.counted(at(23, 19)) else { print("FAIL uncount: \(mistaken)"); exit(1) }
savings.putAside(24, at: at(23, 20))
guard savings.totalPutAside == 24, savings.toGo == 76, savings.waitingCount == 1, savings.total == 36 else { print("FAIL put aside: \(savings)"); exit(1) }
savings.putAside(5, at: at(23, 21))
guard savings.waitingCount == 1, savings.totalPutAside == 29 else { print("FAIL small amount: \(savings)"); exit(1) }
savings.remove(savings.putAside[1])
savings.hadTakeaway(at(23, 22), cost: 18)
guard savings.totalPutAside == 24, savings.waitingCount == 0, savings.spent(inMonthOf: at(24, 9)) == 18 else { print("FAIL spend: \(savings)"); exit(1) }
guard savings.spent(inMonthOf: at(24, 9).addingTimeInterval(20 * 86400)) == 0 else { print("FAIL next month"); exit(1) }
savings.putAside(500, at: at(24, 9))
guard savings.progress == 1, savings.toGo == 0 else { print("FAIL goal reached: \(savings)"); exit(1) }
savings.goal = .init(name: "New shoes", target: 50, started: at(25, 9))
guard savings.totalPutAside == 0 else { print("FAIL old money counted for a new goal"); exit(1) }
savings.putAside(10, at: at(25, 10))
guard savings.totalPutAside == 10, savings.progress == 0.2 else { print("FAIL new goal: \(savings)"); exit(1) }
guard try JSONDecoder().decode(Savings.self, from: JSONEncoder().encode(savings)) == savings else { print("FAIL saving to disk"); exit(1) }
print("ok goal")

// The meal diary
let diary = Diary(folder: .temporaryDirectory.appending(path: "diary-\(UUID())"))
guard diary.all().isEmpty else { print("FAIL diary should start empty"); exit(1) }
var pasta = Meal(date: at(20, 19), name: "Pasta")
try diary.add(pasta, photo: Data([1, 2, 3]))
try diary.add(Meal(date: at(21, 19)), photo: Data([4]))
pasta.name = "Pasta and pesto"
try diary.update(pasta)
guard diary.all().map(\.name) == ["", "Pasta and pesto"], try Data(contentsOf: diary.photo(pasta)) == Data([1, 2, 3]) else { print("FAIL diary: \(diary.all())"); exit(1) }
guard try diary.folder.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup == true else { print("FAIL diary would be backed up"); exit(1) }
try diary.remove(pasta)
guard diary.all().count == 1, !FileManager.default.fileExists(atPath: diary.photo(pasta).path()) else { print("FAIL diary delete"); exit(1) }
print("ok diary")

// The dinner nudge
var plan = Plan()
let nudge = plan.nudgeTimes(for: Schedule(days: [2, 6], start: 18 * 60, end: 23 * 60))
guard nudge.map(\.weekday) == [2, 6], nudge.allSatisfy({ $0.hour == 17 && $0.minute == 0 }) else { print("FAIL nudge: \(nudge)"); exit(1) }
guard plan.nudgeText == "Decide now, before you're starving." else { print("FAIL text: \(plan.nudgeText)"); exit(1) }
plan.chosenTime = 16 * 60 + 30
plan.meals = ["Pasta", " ", "eggs on toast "]
guard plan.nudgeTimes(for: evening).first?.hour == 16, plan.nudgeTimes(for: evening).first?.minute == 30,
      plan.nudgeText == "You could have Pasta or eggs on toast." else { print("FAIL nudge: \(plan.nudgeText)"); exit(1) }
plan.nudges = false
guard plan.nudgeTimes(for: evening).isEmpty else { print("FAIL nudge off"); exit(1) }
print("ok nudge")

// Prices
for cuisine in Prices.cuisines {
    for region in Prices.regions where !(3...25).contains(Prices.typical(cuisine, in: region).price) {
        print("FAIL price of \(cuisine) in \(region)"); exit(1)
    }
}
print("ok prices")

// What each skipped takeaway saves
var order = UsualOrder()
order.cuisine = "Chinese"
order.region = "London"
order.people = 2
func near(_ a: Double, _ b: Double) -> Bool { abs(a - b) < 0.001 }
guard near(order.takeaway, 22), near(order.saving, 22 - 3.2) else { print("FAIL saving: \(order.saving)"); exit(1) }
order.lastOrder = 31.5
order.homeMeal = 3
guard near(order.takeaway, 31.5), near(order.saving, 25.5) else { print("FAIL last order: \(order.saving)"); exit(1) }
order.lastOrder = 4
guard order.saving == 0 else { print("FAIL saving below zero"); exit(1) }
print("ok saving")

// The signing date, read from a profile wrapped in other bytes.
let profile = Data([0x30, 0xff, 0x00]) + (try PropertyListSerialization.data(
    fromPropertyList: ["ExpirationDate": at(28, 9)], format: .xml, options: 0)) + Data([0xff, 0x01])
check("signing date", Signing.expiry(in: profile), at(28, 9))
check("no signing date", Signing.expiry(in: Data([1, 2, 3])), nil)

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

// The settings page's description of the hours.
guard Schedule(start: 23 * 60, end: 6 * 60).summary == "Every day, 23:00 to 06:00",
      Schedule(days: [1, 6, 7], start: 0, end: 0).summary == "Fri, Sat, Sun, 00:00 to 00:00" else { print("FAIL summary"); exit(1) }
print("ok summary")

// The spare copy waits a day longer than the online lock, and goes when its code is removed.
let spares = SpareCopy(folder: .temporaryDirectory.appending(path: UUID().uuidString))
let spareCode = LockedCode(cipher: "abc", made: at(21, 12), opens: at(21, 13))
try spares.save("0427", for: spareCode)
guard spares.read(spareCode, at: at(22, 12)) == nil, spares.read(spareCode, at: at(22, 13)) == "0427",
      spares.read(LockedCode(cipher: "abd", made: at(21, 12), opens: at(21, 13)), at: at(28, 12)) == nil else { print("FAIL spare"); exit(1) }
struct Offline: Error {}
let offline: @Sendable () async throws -> String = { throw Offline() }
guard try await spares.open(spareCode, at: at(22, 13), online: offline) == "0427",
      try await spares.open(spareCode, at: at(22, 13), online: { "online" }) == "online",
      (try? await spares.open(spareCode, at: at(22, 12), online: offline)) == nil,
      (try? await spares.open(spareCode, at: nil, online: offline)) == nil else { print("FAIL spare when offline"); exit(1) }
spares.remove(spareCode)
guard spares.read(spareCode, at: at(28, 12)) == nil else { print("FAIL spare stayed"); exit(1) }
print("ok spare copy")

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
