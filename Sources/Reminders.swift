import Foundation
import UserNotifications

/// Warnings for the two ways the app can stop working without anyone noticing, and the nudge before dinner.
enum Reminders {
    /// How long without a check before saying so.
    static let quietDays = 3

    /// Asks once; iOS remembers the answer.
    static func ask() async {
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        await refresh()
        await refreshNudges()
    }

    /// Replaces the waiting reminders. Only a check restarts the "quiet" one, so it never appears if the redirect hasn't worked.
    static func refresh(afterCheck: Bool = false) async {
        let now = Date.now
        if let expires = Signing.expires {
            for days in [2, 1] {
                await schedule(
                    "signing\(days)",
                    title: "Takeaway Lock stops working in \(days == 1 ? "a day" : "\(days) days")",
                    body: "Connect to your PC and refresh it in Sideloadly.",
                    after: expires.timeIntervalSince(now) - Double(days) * 86400
                )
            }
        }
        guard afterCheck else { return }
        await schedule(
            "quiet",
            title: "Is the redirect still working?",
            body: "It hasn't run for \(quietDays) days. Open Takeaway Lock and press Test the redirect.",
            after: Double(quietDays) * 86400
        )
    }

    /// Replaces the dinner nudges. Called when the app opens and when the plan or the hours change.
    static func refreshNudges() async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: (1...7).map { "nudge\($0)" })
        let plan = Plan.load()
        let content = UNMutableNotificationContent()
        content.title = "What's for dinner?"
        content.body = plan.nudgeText
        content.sound = .default
        for time in plan.nudgeTimes(for: Rules.load().current) {
            let trigger = UNCalendarNotificationTrigger(dateMatching: time, repeats: true)
            try? await center.add(UNNotificationRequest(identifier: "nudge\(time.weekday ?? 0)", content: content, trigger: trigger))
        }
    }

    private static func schedule(_ id: String, title: String, body: String, after seconds: TimeInterval) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [id])
        guard seconds > 0 else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        // Counts seconds rather than waiting for a date, so it doesn't follow a changed clock.
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
        try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }
}

/// The free Apple signature this copy of the app was installed with.
enum Signing {
    /// When iOS will stop opening the app, or nil if it isn't signed (in a simulator).
    static let expires: Date? = {
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let data = try? Data(contentsOf: url) else { return nil }
        return expiry(in: data)
    }()

    /// The profile is a property list wrapped in a signature.
    static func expiry(in profile: Data) -> Date? {
        guard let start = profile.range(of: Data("<?xml".utf8)),
              let end = profile.range(of: Data("</plist>".utf8), in: start.lowerBound..<profile.endIndex),
              let list = try? PropertyListSerialization.propertyList(from: Data(profile[start.lowerBound..<end.upperBound]), format: nil)
        else { return nil }
        return (list as? [String: Any])?["ExpirationDate"] as? Date
    }
}
