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
    @State private var plan = Plan.load()
    @State private var showingPlan = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("No takeaway right now").font(.largeTitle.bold())
                    Text(detail).font(.title3)
                }
                if !plan.trimmedReason.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Why you're stopping").font(.headline)
                        Text(plan.trimmedReason).font(.title.bold())
                    }
                }
                if !plan.realMeals.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Have this instead").font(.headline)
                        ForEach(Array(plan.realMeals.enumerated()), id: \.offset) { Text($0.element).font(.title2) }
                    }
                }
                if let now {
                    let savings = Savings.load()
                    let days = savings.days(now)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("About \(savings.total.pounds) saved").font(.title2.bold())
                        Text("\(days) \(days == 1 ? "day" : "days") without a takeaway")
                    }
                }
                VStack(alignment: .leading, spacing: 14) {
                    Button(plan.trimmedReason.isEmpty && plan.realMeals.isEmpty ? "Add your reason and meals" : "Change your reason and meals") {
                        showingPlan = true
                    }
                    Button("Hidden passcode") { showingCode = true }
                    RedirectTestView()
                    if let now { HealthNotes(now: now) }
                    Text("Last check: \(lastCheck)")
                }
                .font(.subheadline)
                .tint(.black)
                .buttonStyle(UnderlinedButton())
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(24)
        }
        .foregroundStyle(.black)
        .background(Color(red: 1, green: 0.77, blue: 0.18))
        .sheet(isPresented: $showingPlan, onDismiss: { plan = .load() }) { PlanView() }
    }
}

/// A plain text button that still looks tappable on yellow.
struct UnderlinedButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.bold().underline().opacity(configuration.isPressed ? 0.5 : 1)
    }
}

struct ScheduleView: View {
    @Binding var rules: Rules
    let now: Date
    let lastCheck: String
    @Binding var showingCode: Bool
    @State private var draft = Rules.load().current
    @State private var showingPlan = false

    var body: some View {
        NavigationStack {
            Form {
                SavingsSection(now: now)
                Section {
                    Button("My reason, meals and nudge") { showingPlan = true }
                        .sheet(isPresented: $showingPlan) { PlanView() }
                }
                Section("Days") {
                    ForEach([2, 3, 4, 5, 6, 7, 1], id: \.self) { day in
                        Toggle(Calendar.current.weekdaySymbols[day - 1], isOn: Binding(
                            get: { draft.days.contains(day) },
                            set: { if $0 { draft.days.insert(day) } else { draft.days.remove(day) } }
                        ))
                    }
                }
                Section {
                    DatePicker("From", selection: $draft.start.asTime, displayedComponents: .hourAndMinute)
                    DatePicker("To", selection: $draft.end.asTime, displayedComponents: .hourAndMinute)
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
            await Reminders.refreshNudges()
        }
    }
}
