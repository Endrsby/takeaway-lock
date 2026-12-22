import AppIntents
import Foundation

/// Run by a Shortcuts automation each time a delivery app opens.
/// Outside blocked hours it finishes silently; during them it brings this app to the front.
struct CheckTakeawayLock: AppIntent {
    static let title: LocalizedStringResource = "Check Takeaway Lock"
    static let description = IntentDescription("Opens Takeaway Lock if delivery apps are blocked right now.")
    static let supportedModes: IntentModes = [.background, .foreground(.dynamic)]

    /// Returns whether it is blocked, so a shortcut can also act on it (for example, Go to Home Screen).
    func perform() async throws -> some IntentResult & ReturnsValue<Bool> {
        // Saved first, so "started" with no result means the check ran but was cut short.
        LastCheck.save("started")
        // If the real time can't be confirmed, treat it as blocked: delivery apps need the internet anyway.
        if let now = await TrustedTime.shared.now(), Schedule.load().blockedUntil(now) == nil {
            LastCheck.save("not blocked")
            return .result(value: false)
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
            shortTitle: "Check Takeaway Lock",
            systemImageName: "lock.fill"
        )
    }
}

/// What happened the last time the automation ran, shown in the app so a silent failure can be seen.
enum LastCheck {
    private static let key = "lastCheck"

    static func save(_ outcome: String) {
        UserDefaults.standard.set("\(Date.now.formatted(date: .abbreviated, time: .standard)): \(outcome)", forKey: key)
    }

    static var text: String { UserDefaults.standard.string(forKey: key) ?? "never" }
}
