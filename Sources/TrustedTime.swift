import Foundation

/// The real time, taken from the internet because the phone's own clock can be changed to dodge a block.
actor TrustedTime {
    static let shared = TrustedTime()

    /// Hours are always UK time, so changing the phone's time zone doesn't move a block.
    static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/London")!
        return calendar
    }()

    /// Both answer directly rather than from a cache, so their Date header is current.
    private static let servers = [
        URL(string: "https://www.google.com/generate_204")!,
        URL(string: "https://www.cloudflare.com/cdn-cgi/trace")!,
    ]

    /// `ContinuousClock` keeps counting during sleep and ignores changes to the date and time.
    private var synced: (date: Date, at: ContinuousClock.Instant)?

    /// The current time, or nil if it can't be confirmed.
    func now() async -> Date? {
        if synced == nil, let date = await Self.fetch() {
            synced = (date, .now)
        }
        guard let synced else { return nil }
        let elapsed = synced.at.duration(to: .now)
        return synced.date.addingTimeInterval(Double(elapsed.components.seconds))
    }

    /// Asks every server at once and uses the first good answer.
    private static func fetch() async -> Date? {
        await withTaskGroup(of: Date?.self) { group in
            for server in servers {
                group.addTask { await date(from: server) }
            }
            for await date in group {
                if let date {
                    group.cancelAll()
                    return date
                }
            }
            return nil
        }
    }

    private static func date(from server: URL) async -> Date? {
        let settings = URLSessionConfiguration.ephemeral
        settings.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        settings.timeoutIntervalForResource = 5
        let session = URLSession(configuration: settings)
        defer { session.finishTasksAndInvalidate() }
        guard let (_, response) = try? await session.data(from: server),
              let http = response as? HTTPURLResponse,
              http.url?.host() == server.host(),
              let header = http.value(forHTTPHeaderField: "Date")
        else { return nil }
        return parse(header)
    }

    /// Reads an HTTP date such as "Tue, 22 Dec 2026 11:03:44 GMT".
    static func parse(_ header: String) -> Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "GMT")
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
        return formatter.date(from: header)
    }
}
