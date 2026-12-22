import AppIntents

/// Run by a Shortcuts automation each time a delivery app opens.
/// Outside blocked hours it finishes silently; during them it brings this app to the front.
struct CheckTakeawayLock: AppIntent {
    static let title: LocalizedStringResource = "Check Takeaway Lock"
    static let description = IntentDescription("Opens Takeaway Lock if delivery apps are blocked right now.")
    static let supportedModes: IntentModes = [.background, .foreground(.dynamic)]

    /// Returns whether it is blocked, so a shortcut can also act on it (for example, Go to Home Screen).
    func perform() async throws -> some IntentResult & ReturnsValue<Bool> {
        guard Schedule.load().blockedUntil(.now) != nil else { return .result(value: false) }
        if systemContext.currentMode.canContinueInForeground {
            try? await continueInForeground(alwaysConfirm: false)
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
