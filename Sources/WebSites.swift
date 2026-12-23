import Foundation

/// Which addresses the browser opens, kept apart from the screens so it can be tested on its own.
enum WebSites {
    /// Matched anywhere in the site's name, so copies served through a translator count too.
    private static let delivery = ["deliveroo", "ubereats", "just-eat", "justeat"]

    static func isDelivery(_ url: URL?) -> Bool {
        guard let url, let host = url.host()?.lowercased() else { return false }
        return delivery.contains(where: host.contains) || (host.hasSuffix("uber.com") && url.path().lowercased().contains("eats"))
    }

    /// Reads what was typed as an address, or as something to search for.
    static func url(typed text: String) -> URL? {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        if !text.contains(" "), let url = URL(string: text), ["http", "https"].contains(url.scheme?.lowercased()), url.host() != nil { return url }
        if !text.contains(" "), let url = URL(string: "https://\(text)"), let host = url.host(),
           host.contains("."), !host.hasSuffix("."), !host.hasPrefix(".") { return url }
        var search = URLComponents(string: "https://www.google.com/search")!
        search.queryItems = [URLQueryItem(name: "q", value: text)]
        // A plus sign means a space in a search address, so a typed one has to be spelled out.
        search.percentEncodedQuery = search.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        return search.url
    }
}
