import CryptoKit
import Foundation

/// A second copy of a hidden passcode, for the day the online key can't be reached.
/// It is only scrambled: the key is in this app, so someone with the right tools could read it early.
/// The online lock is the real one, and this opens a day after it.
struct SpareCopy {
    static let wait: TimeInterval = 24 * 3600

    let folder: URL

    static let shared = SpareCopy(folder: .applicationSupportDirectory.appending(path: "Spare"))

    static func opens(_ code: LockedCode) -> Date { code.opens.addingTimeInterval(wait) }

    struct Failure: Error {}

    /// Saves the spare, then reads it back from the phone. Throws unless it comes back exactly right.
    func save(_ text: String, for code: LockedCode) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        // Kept out of backups, where it would be easiest to find.
        try folder.leaveOutOfBackups()
        try AES.GCM.seal(Data(text.utf8), using: key(code)).combined!.write(to: file(code), options: .atomic)
        guard read(code, at: Self.opens(code)) == text else { throw Failure() }
    }

    /// The passcode, or nil if it is too early or there is no spare.
    func read(_ code: LockedCode, at now: Date) -> String? {
        guard now >= Self.opens(code),
              let data = try? Data(contentsOf: file(code)),
              let box = try? AES.GCM.SealedBox(combined: data),
              let text = try? AES.GCM.open(box, using: key(code)) else { return nil }
        return String(decoding: text, as: UTF8.self)
    }

    func has(_ code: LockedCode) -> Bool { FileManager.default.fileExists(atPath: file(code).path(percentEncoded: false)) }

    /// Opens the online lock, or the spare if that fails and its extra day has passed.
    func open(_ code: LockedCode, at now: Date?, online: @Sendable () async throws -> String) async throws -> String {
        do {
            return try await online()
        } catch {
            guard let now, let spare = read(code, at: now) else { throw error }
            return spare
        }
    }

    func remove(_ code: LockedCode) { try? FileManager.default.removeItem(at: file(code)) }

    private func file(_ code: LockedCode) -> URL {
        folder.appending(path: SHA256.hash(data: Data(code.id.utf8)).map { String(format: "%02x", $0) }.joined())
    }

    private func key(_ code: LockedCode) -> SymmetricKey {
        SymmetricKey(data: SHA256.hash(data: Data(("Takeaway Lock spare copy " + code.id).utf8)))
    }
}
