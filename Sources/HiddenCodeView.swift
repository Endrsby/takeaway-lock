import SwiftUI

/// Makes a Screen Time passcode nobody gets to learn, and gives it back when the time is up.
struct HiddenCodeView: View {
    private enum Step { case home, length, backup, read, done }

    private static let lengths: [(name: String, seconds: Double)] = [
        ("1 hour", 3600), ("7 days", 7 * 86400), ("30 days", 30 * 86400),
    ]

    @State private var step = Step.home
    @State private var codes = LockedCode.all()
    @State private var length = 3600.0
    @State private var digits: [Int] = []
    @State private var current: LockedCode?
    @State private var copied = false
    @State private var busy = false
    @State private var reading = false
    @State private var problem = ""
    @State private var revealed: [String: String] = [:]
    @State private var speaker = Speaker()
    @State private var now: Date?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                switch step {
                case .home: home
                case .length: lengthStep
                case .backup: backupStep
                case .read: readStep
                case .done: doneStep
                }
                if !problem.isEmpty {
                    Text(problem).foregroundStyle(.red)
                }
            }
            .navigationTitle("Hidden passcode")
            .toolbar {
                // Closing halfway would lose a code that may already be on the phone.
                if step == .home || step == .length {
                    Button("Close") { dismiss() }
                }
            }
        }
        .interactiveDismissDisabled(step != .home)
        .task {
            while !Task.isCancelled {
                now = await TrustedTime.shared.now()
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    // MARK: Steps

    @ViewBuilder private var home: some View {
        ForEach(codes) { code in
            Section("Made \(Self.format(code.made))") {
                if let text = revealed[code.id] {
                    Text(text).font(.title2.bold())
                } else if let now, now >= code.opens {
                    Button("Show my passcode") { reveal(code) }.disabled(busy)
                } else {
                    Text("Locked until \(Self.format(code.opens))")
                }
                Button("Copy backup") { UIPasteboard.general.string = code.cipher }
            }
        }
        Section {
            Button("Make a hidden passcode") { go(.length) }
        } footer: {
            Text("The app makes a Screen Time passcode and reads it out while you type it. You can't see it again until the time is up.")
        }
    }

    @ViewBuilder private var lengthStep: some View {
        Section {
            Text("Finish your Screen Time settings first. You can't change them until the time is up.")
            Picker("Keep it locked for", selection: $length) {
                ForEach(Self.lengths, id: \.seconds) { Text($0.name).tag($0.seconds) }
            }
            .pickerStyle(.inline)
        }
        Button(busy ? "Making it…" : "Next") { make() }.disabled(busy)
    }

    @ViewBuilder private var backupStep: some View {
        Section {
            Text("Copy the backup and paste it into an email to yourself. If this app stops opening, the web page can use it to get your passcode back.")
            Button(copied ? "Copied" : "Copy backup") {
                UIPasteboard.general.string = current?.cipher
                copied = true
            }
        }
        Button("I've emailed it, next") { go(.read) }.disabled(!copied)
    }

    @ViewBuilder private var readStep: some View {
        Section {
            Text("1. Turn your volume up.")
            Text("2. Press the button below. In Settings, go to Screen Time > Passcode & Management > Change Screen Time Passcode. If there's no passcode yet, it's called Lock Screen Time Settings. On iOS 26 both are on the Screen Time page itself.")
            Text("3. Stop at the screen asking for a new passcode. Type each digit you hear, and press delete when you hear \"delete\".")
        } footer: {
            Text("You get 40 seconds to find the screen. You can pause it from Control Center.")
        }
        Button(busy ? "Getting ready…" : reading ? "Start again" : "Start and open Settings") { read() }.disabled(busy)
        if reading {
            Text("Reading now. Go to Settings.")
            Button("Open Settings") { Task { await openSettings() } }
        }
        Button("My iPhone accepted it") {
            speaker.stop()
            reading = false
            go(.done)
        }
        .disabled(busy)
    }

    @ViewBuilder private var doneStep: some View {
        Section {
            Text("If the iPhone asks for an Apple Account for passcode recovery, skip it.")
            if let current { Text("Your passcode comes back here on \(Self.format(current.opens)).") }
        }
        Button("Finish") {
            digits = []
            current = nil
            go(.home)
        }
        Button("I need to hear it again") { go(.read) }
    }

    // MARK: Actions

    private func go(_ next: Step) {
        problem = ""
        step = next
    }

    private func make() {
        run("That didn't work. Check your internet and try again.") {
            guard let now = await TrustedTime.shared.now() else { throw Timelock.Failure(reason: "no time") }
            let digits = Typing.randomCode()
            let timelock = try Timelock()
            let text = "Screen Time passcode: " + digits.map(String.init).joined()
            let cipher = try await timelock.lock(text, until: now.addingTimeInterval(length))
            let code = LockedCode(cipher: cipher, made: now, opens: try await timelock.opens(cipher))
            // Saved before a single digit is read out.
            try code.save()
            codes = LockedCode.all()
            current = code
            self.digits = digits
            copied = false
            go(.backup)
        }
    }

    private func read() {
        run("Your iPhone couldn't read it out. Try again.") {
            reading = false
            try speaker.play(Speaker.script(for: digits)) { reading = false }
            reading = true
            await openSettings()
        }
    }

    /// Apple only documents a link to an app's own settings, so if the Screen Time one stops working, that is used.
    private func openSettings() async {
        #if DEBUG
        let link = UserDefaults.standard.string(forKey: "settingsLink") ?? "App-prefs:SCREEN_TIME"
        #else
        let link = "App-prefs:SCREEN_TIME"
        #endif
        for link in [link, UIApplication.openSettingsURLString] {
            if let url = URL(string: link), await UIApplication.shared.open(url) { return }
        }
    }

    private func reveal(_ code: LockedCode) {
        run("Couldn't get the key. Check your internet and try again in a minute.") {
            revealed[code.id] = try await Timelock().unlock(code.cipher)
        }
    }

    private func run(_ failure: String, _ work: @escaping () async throws -> Void) {
        problem = ""
        busy = true
        Task {
            do { try await work() } catch { problem = "\(failure) (\(error))" }
            busy = false
        }
    }

    private static func format(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.timeZone = TrustedTime.calendar.timeZone
        formatter.dateFormat = "EEE d MMM, HH:mm"
        return formatter.string(from: date)
    }
}
