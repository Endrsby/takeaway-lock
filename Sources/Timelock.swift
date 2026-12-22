import Foundation
import JavaScriptCore

/// Locks text until a chosen time, using keys that drand publishes on a schedule and nobody has early.
/// The locked text is the same format as the web page's, so either can open it.
actor Timelock {
    struct Failure: Error { let reason: String }

    private static let keyServers = ["https://api.drand.sh", "https://api2.drand.sh", "https://drand.cloudflare.com"]

    private let context: JSContext

    /// - Parameter scripts: The folder holding prelude.js and tlock.js.
    init(scripts: URL = Bundle.main.bundleURL) throws {
        guard let context = JSContext() else { throw Failure(reason: "no JavaScript") }
        let random: @convention(block) (Int) -> [UInt8] = { count in
            var bytes = [UInt8](repeating: 0, count: count)
            // Never carry on with predictable numbers.
            precondition(SecRandomCopyBytes(kSecRandomDefault, count, &bytes) == errSecSuccess)
            return bytes
        }
        context.setObject(random, forKeyedSubscript: "nativeRandom" as NSString)
        for name in ["prelude.js", "tlock.js"] {
            context.evaluateScript(try String(contentsOf: scripts.appending(path: name), encoding: .utf8))
        }
        if let exception = context.exception { throw Failure(reason: "\(exception)") }
        self.context = context
    }

    func lock(_ text: String, until date: Date) throws -> String {
        let round = try call("roundFor", [date.timeIntervalSince1970 * 1000]).toInt32()
        return try settle(call("lock", [text, round]))
    }

    /// When the key for this locked text comes out. Throws if the text isn't a complete locked code.
    func opens(_ cipher: String) throws -> Date {
        let round = try call("roundIn", [cipher]).toInt32()
        return Date(timeIntervalSince1970: try call("timeOf", [round]).toDouble() / 1000)
    }

    /// Fetches the key and unlocks the text. Before the time is up there is no key, so this throws.
    func unlock(_ cipher: String) async throws -> String {
        let path = try call("keyUrl", [cipher].map { try call("roundIn", [$0]).toInt32() }).toString()!
        let key = try await Self.fetch(URL(string: path)!.path(percentEncoded: false))
        let beacon = context.objectForKeyedSubscript("JSON").invokeMethod("parse", withArguments: [key])!
        return try settle(call("unlock", [cipher, beacon]))
    }

    private static func fetch(_ path: String) async throws -> String {
        for server in keyServers {
            var request = URLRequest(url: URL(string: server + path)!)
            request.timeoutInterval = 10
            if let (data, response) = try? await URLSession.shared.data(for: request),
               (response as? HTTPURLResponse)?.statusCode == 200 {
                return String(decoding: data, as: UTF8.self)
            }
        }
        throw Failure(reason: "no key")
    }

    private func call(_ name: String, _ arguments: [Any]) throws -> JSValue {
        context.exception = nil
        let result = context.objectForKeyedSubscript("Tlock").invokeMethod(name, withArguments: arguments)
        if let exception = context.exception { throw Failure(reason: "\(exception)") }
        guard let result else { throw Failure(reason: "no result") }
        return result
    }

    /// Reads a finished promise. Nothing here waits on timers or the network, so it is done as soon as the call returns.
    private func settle(_ promise: JSValue) throws -> String {
        var outcome: Result<String, Failure> = .failure(Failure(reason: "not finished"))
        let success: @convention(block) (String) -> Void = { outcome = .success($0) }
        let failure: @convention(block) (JSValue) -> Void = { outcome = .failure(Failure(reason: "\($0)")) }
        promise.invokeMethod("then", withArguments: [
            JSValue(object: success, in: context)!, JSValue(object: failure, in: context)!,
        ])
        return try outcome.get()
    }
}
