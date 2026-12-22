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
    @State private var rules = Rules.load()
    @State private var lastCheck = LastCheck.text
    @State private var showingCode = false

    var body: some View {
        Group {
            if let now {
                if rules.chosen, let until = rules.blockedUntil(now) {
                    BlockedView(detail: "Blocked until \(until.ukTime)", now: now, lastCheck: lastCheck, showingCode: $showingCode)
                } else {
                    ScheduleView(rules: $rules, now: now, lastCheck: lastCheck, showingCode: $showingCode)
                }
            } else {
                BlockedView(detail: "Checking the real time. This needs the internet.", now: nil, lastCheck: lastCheck, showingCode: $showingCode)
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
        .task { await Reminders.ask() }
    }
}

extension Date {
    var ukTime: String { ukFormat("HH:mm") }
    var ukDayAndTime: String { ukFormat("EEEE 'at' HH:mm") }

    private func ukFormat(_ format: String) -> String {
        let formatter = DateFormatter()
        formatter.timeZone = TrustedTime.calendar.timeZone
        formatter.dateFormat = format
        return formatter.string(from: self)
    }
}

struct BlockedView: View {
    let detail: String
    let now: Date?
    let lastCheck: String
    @Binding var showingCode: Bool

    var body: some View {
        VStack(spacing: 16) {
            Text("No takeaway right now").font(.largeTitle.bold())
            Text(detail).font(.title2)
            if let now {
                let savings = Savings.load()
                let days = savings.days(now)
                Text("\(days) \(days == 1 ? "day" : "days") without a takeaway.\nAbout \(savings.total.pounds) saved.")
                    .font(.title3.bold())
                    .padding(.vertical, 16)
                HealthNotes(now: now).font(.footnote)
            }
            RedirectTestView().bold()
            Button("Hidden passcode") { showingCode = true }.bold()
            Text("Last check: \(lastCheck)").font(.footnote).padding(.top, 16)
        }
        .multilineTextAlignment(.center)
        .foregroundStyle(.black)
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(red: 1, green: 0.77, blue: 0.18))
    }
}

struct ScheduleView: View {
    @Binding var rules: Rules
    let now: Date
    let lastCheck: String
    @Binding var showingCode: Bool
    @State private var draft = Rules.load().current

    var body: some View {
        NavigationStack {
            Form {
                SavingsSection(now: now)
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
                    Button("Save", action: save).disabled(draft == rules.current && rules.chosen)
                } header: {
                    Text("Hours")
                } footer: {
                    if rules.removesHours(draft) {
                        Text("You're removing blocked hours, so the old ones stay for 24 more hours.")
                    } else if let end = rules.removedHoursEnd(now) {
                        Text("The hours you removed stay blocked until \(end.ukDayAndTime).")
                    } else {
                        Text("UK time. Adding hours works straight away. Removing them takes 24 hours.")
                    }
                }
                Section {
                    RedirectTestView()
                    Text("Last check: \(lastCheck)")
                    HealthNotes(now: now)
                }
            }
            .navigationTitle("Takeaway Lock")
            .toolbar {
                Button("Hidden passcode") { showingCode = true }
            }
        }
    }

    private func save() {
        Task {
            // Checked again here so a block that has just started can't be edited away.
            guard let now = await TrustedTime.shared.now(), !rules.chosen || rules.blockedUntil(now) == nil else { return }
            rules.choose(draft, at: now)
            rules.save()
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
