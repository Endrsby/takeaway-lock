import SwiftUI

/// Everything the screens show. The redirect check writes to the same places while the app is open, so it is re-read often.
@MainActor @Observable
final class Store {
    /// The real time, or nil until it has been confirmed.
    private(set) var now: Date?
    private(set) var savings = Savings.load()
    private(set) var meals = Diary.shared.all()
    private(set) var lastCheck = LastCheck.text
    var rules = Rules.load()
    var order = UsualOrder.load()
    var plan = Plan.load()

    /// When the current block ends. Hours nobody has chosen yet don't lock the app itself.
    var blockedUntil: Date? {
        guard let now, rules.chosen else { return nil }
        return rules.blockedUntil(now)
    }

    func keepUpToDate() async {
        while !Task.isCancelled {
            now = await TrustedTime.shared.now()
            let latest = Savings.load()
            if latest != savings { savings = latest }
            if LastCheck.text != lastCheck { lastCheck = LastCheck.text }
            if let now, savings.since == nil { change { $0.start(now) } }
            try? await Task.sleep(for: .seconds(1))
        }
    }

    func change(_ edit: (inout Savings) -> Void) {
        var latest = Savings.load()
        edit(&latest)
        latest.save()
        savings = latest
    }

    func reloadMeals() { meals = Diary.shared.all() }
}
