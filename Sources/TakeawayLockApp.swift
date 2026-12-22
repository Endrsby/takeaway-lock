import AppIntents
import SwiftUI

@main
struct TakeawayLockApp: App {
    init() {
        TakeawayLockShortcuts.updateAppShortcutParameters()
    }

    var body: some Scene {
        WindowGroup { RootView() }
    }
}

struct RootView: View {
    /// The real time, or nil until it has been confirmed.
    @State private var now: Date?
    @State private var schedule = Schedule.load()
    @State private var lastCheck = LastCheck.text
    @State private var showingCode = false

    var body: some View {
        Group {
            if let now {
                if let until = schedule.blockedUntil(now) {
                    BlockedView(detail: "Blocked until \(Self.clock.string(from: until))", lastCheck: lastCheck, showingCode: $showingCode)
                } else {
                    ScheduleView(saved: $schedule, lastCheck: lastCheck, showingCode: $showingCode)
                }
            } else {
                BlockedView(detail: "Checking the real time. This needs the internet.", lastCheck: lastCheck, showingCode: $showingCode)
            }
        }
        .sheet(isPresented: $showingCode) { HiddenCodeView() }
        // Keeps the screen up to date as blocks start and end.
        .task {
            while !Task.isCancelled {
                now = await TrustedTime.shared.now()
                lastCheck = LastCheck.text
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    private static let clock: DateFormatter = {
        let formatter = DateFormatter()
        formatter.timeZone = TrustedTime.calendar.timeZone
        formatter.dateFormat = "HH:mm"
        return formatter
    }()
}

struct BlockedView: View {
    let detail: String
    let lastCheck: String
    @Binding var showingCode: Bool

    var body: some View {
        VStack(spacing: 16) {
            Text("No takeaway right now").font(.largeTitle.bold())
            Text(detail).font(.title2)
            Text("Last check: \(lastCheck)").font(.footnote).padding(.top, 24)
            Button("Hidden passcode") { showingCode = true }.bold().underline()
        }
        .multilineTextAlignment(.center)
        .foregroundStyle(.black)
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(red: 1, green: 0.77, blue: 0.18))
    }
}

struct ScheduleView: View {
    @Binding var saved: Schedule
    let lastCheck: String
    @Binding var showingCode: Bool
    @State private var draft = Schedule.load()

    var body: some View {
        NavigationStack {
            Form {
                Section("Days") {
                    ForEach([2, 3, 4, 5, 6, 7, 1], id: \.self) { day in
                        Toggle(Calendar.current.weekdaySymbols[day - 1], isOn: Binding(
                            get: { draft.days.contains(day) },
                            set: { if $0 { draft.days.insert(day) } else { draft.days.remove(day) } }
                        ))
                    }
                }
                Section {
                    DatePicker("From", selection: time(\.start), displayedComponents: .hourAndMinute)
                    DatePicker("To", selection: time(\.end), displayedComponents: .hourAndMinute)
                } header: {
                    Text("Hours")
                } footer: {
                    Text("UK time. You can't change these while a block is running.")
                }
                Button("Save") {
                    Task {
                        // Checked again here so a block that has just started can't be edited away.
                        guard let now = await TrustedTime.shared.now(), saved.blockedUntil(now) == nil else { return }
                        draft.save()
                        saved = draft
                    }
                }
                .disabled(draft == saved)
                Section {
                    Button("Hidden passcode") { showingCode = true }
                }
                Section("Last check") {
                    Text(lastCheck)
                }
            }
            .navigationTitle("Takeaway Lock")
        }
    }

    private func time(_ path: WritableKeyPath<Schedule, Int>) -> Binding<Date> {
        let calendar = Calendar.current
        return Binding(
            get: {
                let minutes = draft[keyPath: path]
                return calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: .now) ?? .now
            },
            set: {
                let parts = calendar.dateComponents([.hour, .minute], from: $0)
                draft[keyPath: path] = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
            }
        )
    }
}
