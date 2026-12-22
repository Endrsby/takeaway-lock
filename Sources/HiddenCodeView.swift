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
    @State private var removing: LockedCode?
    @State private var stopping = false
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
                switch step {
                case .home, .length: Button("Close") { dismiss() }
                case .backup: Button("Cancel") { discard() }
                case .read: Button("Cancel") { if current?.status == .made { discard() } else { stopping = true } }.disabled(busy)
                case .done: EmptyView()
                }
            }
        }
        .interactiveDismissDisabled(step != .home)
        .onAppear {
            guard step == .home else { return }
            for code in codes where code.status == .made { remove(code) }
        }
        .confirmationDialog("Did your iPhone accept the new passcode?", isPresented: $stopping, titleVisibility: .visible) {
            Button("Yes, keep it") { accept() }
            Button("No, remove it", role: .destructive) { discard() }
        } message: {
            Text("If your iPhone is using it and you remove it, you can't get it back.")
        }
        .confirmationDialog("Remove this passcode?", isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }), titleVisibility: .visible, presenting: removing) { code in
            Button("Remove it", role: .destructive) { remove(code) }
        } message: { _ in
            Text("If your iPhone is using it, you can't get it back.")
        }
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
                if code.status == .read {
                    Text("Did your iPhone accept this one?")
                    Button("Yes, keep it") { mark(code, .used) }
                    Button("No, remove it", role: .destructive) { removing = code }
                }
                if let text = revealed[code.id] {
                    Text(text).font(.title2.bold())
                } else if let now, now >= code.opens {
                    Button("Show my passcode") { reveal(code) }.disabled(busy)
                } else {
                    Text("Locked until \(Self.format(code.opens))")
                    if SpareCopy.shared.has(code) {
                        Text("A spare copy is on this iPhone. If the online key can't be reached, it opens \(Self.format(SpareCopy.opens(code))).").font(.footnote)
                    }
                }
                Button("Copy backup") { UIPasteboard.general.string = code.cipher }
                if code.status != .read, let now, now >= code.opens {
                    Button("Remove", role: .destructive) { removing = code }
                }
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
        // Before anything has been read out there is nothing to accept.
        Button("My iPhone accepted it") { accept() }.disabled(busy || current?.status == .made)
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

    private func mark(_ code: LockedCode, _ status: LockedCode.Status) {
        do { try code.mark(status) } catch { problem = "That didn't save. Try again." }
        codes = LockedCode.all()
        if current?.id == code.id { current?.status = status }
    }

    private func remove(_ code: LockedCode) {
        do {
            try code.remove()
            SpareCopy.shared.remove(code)
        } catch { problem = "That didn't save. Try again." }
        codes = LockedCode.all()
    }

    private func accept() {
        stopReading()
        if let current { mark(current, .used) }
        go(.done)
    }

    private func discard() {
        stopReading()
        if let current { remove(current) }
        digits = []
        current = nil
        go(.home)
    }

    private func stopReading() {
        speaker.stop()
        reading = false
    }

    private func make() {
        run("That didn't work. Check your internet and try again.") {
            guard let now = await TrustedTime.shared.now() else { throw Timelock.Failure(reason: "no time") }
            let digits = Typing.randomCode()
            let timelock = try Timelock()
            let text = "Screen Time passcode: " + digits.map(String.init).joined()
            let cipher = try await timelock.lock(text, until: now.addingTimeInterval(length))
            let code = LockedCode(cipher: cipher, made: now, opens: try await timelock.opens(cipher), status: .made)
            // Both copies are saved and checked before a single digit is read out.
            try SpareCopy.shared.save(text, for: code)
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
            // Marked first: from here on it may be on the phone, even if the app is closed.
            if let current, current.status != .used { mark(current, .read) }
            try speaker.play(Speaker.script(for: digits)) { reading = false }
            reading = true
            await openSettings()
        }
    }

    /// Asks for Screen Time, though iOS 27.2 stops at the front page of Settings.
    /// Apple only documents a link to an app's own settings, so that is used if the first one stops working.
    private func openSettings() async {
        for link in ["App-prefs:SCREEN_TIME", UIApplication.openSettingsURLString] {
            if let url = URL(string: link), await UIApplication.shared.open(url) { return }
        }
    }

    private func reveal(_ code: LockedCode) {
        run("Couldn't get the key. Check your internet and try again in a minute.") {
            revealed[code.id] = try await SpareCopy.shared.open(code, at: now) { [cipher = code.cipher] in try await Timelock().unlock(cipher) }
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
