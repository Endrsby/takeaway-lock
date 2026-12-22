import AppIntents
import Foundation

/// Run by a Shortcuts automation each time a delivery app opens.
/// Outside blocked hours it finishes silently; during them it brings this app to the front.
/// Keep this type's name: the person's automation finds the check by it.
struct CheckTakeawayLock: AppIntent {
    static let title: LocalizedStringResource = "Check Doorstop"
    static let description = IntentDescription("Opens Doorstop if delivery apps are blocked right now.")
    static let supportedModes: IntentModes = [.background, .foreground(.dynamic)]

    /// Returns whether it is blocked, so a shortcut can also act on it (for example, Go to Home Screen).
    func perform() async throws -> some IntentResult & ReturnsValue<Bool> {
        // Saved first, so "started" with no result means the check ran but was cut short.
        LastCheck.save("started")
        // Starts the "hasn't run for days" count again.
        await Reminders.refresh(afterCheck: true)
        // If the real time can't be confirmed, treat it as blocked: delivery apps need the internet anyway.
        if let now = await TrustedTime.shared.now() {
            guard Rules.load().blockedUntil(now) != nil else {
                LastCheck.save("not blocked")
                return .result(value: false)
            }
            if !RedirectTest.isRunning {
                var savings = Savings.load()
                savings.avoid(now, price: UsualOrder.load().saving)
                savings.save()
            }
        }
        guard systemContext.currentMode.canContinueInForeground else {
            LastCheck.save("blocked, but iOS didn't allow switching")
            return .result(value: true)
        }
        do {
            try await continueInForeground(alwaysConfirm: false)
            LastCheck.save("blocked, switched to this app")
        } catch {
            LastCheck.save("blocked, but switching failed: \(error)")
        }
        return .result(value: true)
    }
}

/// Registers the check with the system, so Shortcuts lists it under this app without being set up first.
struct TakeawayLockShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: CheckTakeawayLock(),
            phrases: ["Check \(.applicationName)"],
            shortTitle: "Check Doorstop",
            systemImageName: "lock.fill"
        )
    }
}

/// What happened the last time the automation ran, shown in the app so a silent failure can be seen.
enum LastCheck {
    private static let key = "lastCheck", countKey = "checkCount"

    /// Call with "started" first, then with how it went.
    static func save(_ outcome: String) {
        let defaults = UserDefaults.standard
        if outcome == "started" { defaults.set(count + 1, forKey: countKey) }
        defaults.set("\(Date.now.formatted(date: .abbreviated, time: .standard)): \(outcome)", forKey: key)
    }

    static var text: String { UserDefaults.standard.string(forKey: key) ?? "never" }

    /// How many checks have ever run. Unlike a time, this can't be confused by a clock change.
    static var count: Int { UserDefaults.standard.integer(forKey: countKey) }
}

/// A test the person starts, then opens a delivery app. If no check runs, the redirect has stopped.
enum RedirectTest {
    private static let key = "testStartedAtCount", timeKey = "testStartedAt"

    /// A test nobody finished ends by itself after ten minutes, so it can't stop skipped takeaways being counted.
    static var isRunning: Bool {
        guard UserDefaults.standard.object(forKey: key) != nil,
              let started = UserDefaults.standard.object(forKey: timeKey) as? Date else { return false }
        return abs(started.timeIntervalSinceNow) < 600
    }

    static func start() {
        UserDefaults.standard.set(LastCheck.count, forKey: key)
        UserDefaults.standard.set(Date.now, forKey: timeKey)
    }

    static func stop() { UserDefaults.standard.removeObject(forKey: key) }

    /// Whether a check has run since the test began.
    static var passed: Bool { isRunning && LastCheck.count > UserDefaults.standard.integer(forKey: key) }
}
