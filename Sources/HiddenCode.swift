import Foundation

/// A hidden Screen Time passcode, kept only in its locked form.
struct LockedCode: Codable, Identifiable, Equatable {
    var cipher: String
    var made: Date
    var opens: Date
    /// Missing on codes made before version 1.9, which are always kept.
    var status: Status?
    var id: String { cipher }

    enum Status: String, Codable {
        /// Nothing has been read out, so it can't be on the phone.
        case made
        /// Read out, but nobody has said whether the iPhone took it.
        case read
        case used
    }

    private static let key = "lockedCodes"

    /// Newest first.
    static func all() -> [LockedCode] {
        guard let data = UserDefaults.standard.data(forKey: key) else { return [] }
        return (try? JSONDecoder().decode([LockedCode].self, from: data)) ?? []
    }

    /// Adds to the list and never replaces it: an older code may still be the one on the phone.
    func save() throws { try Self.store([self] + Self.all()) }

    func mark(_ status: Status) throws {
        try Self.store(Self.all().map { code in
            var code = code
            if code.id == id { code.status = status }
            return code
        })
    }

    func remove() throws { try Self.store(Self.all().filter { $0.id != id }) }

    private static func store(_ codes: [LockedCode]) throws {
        UserDefaults.standard.set(try JSONEncoder().encode(codes), forKey: key)
    }
}

/// Turns a passcode into keys to press, with wrong digits typed and deleted so it is hard to remember.
enum Typing {
    enum Key: Equatable {
        case digit(Int)
        case delete

        /// The name of the recording that says it.
        var clip: String {
            switch self {
            case .digit(let digit): "\(digit)"
            case .delete: "delete"
            }
        }
    }

    static func randomCode() -> [Int] { (0..<4).map { _ in Int.random(in: 0...9) } }

    /// iOS submits on the fourth digit, so wrong digits only go before the first three, each deleted straight away.
    static func keys(for code: [Int]) -> [Key] {
        let decoys = (0..<3).map { _ in Int.random(in: 0..<3) }
        return code.enumerated().flatMap { index, digit -> [Key] in
            decoys.filter { $0 == index }.flatMap { _ in [.digit(.random(in: 0...9)), .delete] } + [.digit(digit)]
        }
    }
}
