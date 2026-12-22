import SwiftUI

struct SettingsView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var showingCode = false
    @State private var showingPlan = false
    @State private var showingOrder = false
    @State private var showingGoal = false

    var body: some View {
        @Bindable var store = store
        NavigationStack {
            List {
                Section {
                    NavigationLink("Blocked days and hours") { HoursView() }
                    Button("Hidden passcode") { showingCode = true }
                        .sheet(isPresented: $showingCode) { HiddenCodeView() }
                }
                Section {
                    Button("My goal") { showingGoal = true }
                        .sheet(isPresented: $showingGoal) { GoalView(startsFresh: false) }
                    Button("Each skipped takeaway saves about \(store.order.saving.pounds)") { showingOrder = true }
                        .sheet(isPresented: $showingOrder) { UsualOrderView(order: $store.order) }
                    NavigationLink("Money") { MoneyList() }
                }
                Section {
                    Button("My reason, meals and nudge") { showingPlan = true }
                        .sheet(isPresented: $showingPlan, onDismiss: { store.plan = .load() }) { PlanView() }
                }
                Section {
                    RedirectTestView()
                    Text("Last check: \(store.lastCheck)")
                    if let now = store.now { HealthNotes(now: now) }
                }
            }
            .navigationTitle("Settings")
            .toolbar { Button("Close") { dismiss() } }
        }
    }
}

struct HoursView: View {
    @Environment(Store.self) private var store
    @State private var draft = Rules.load().current

    private var rules: Rules { store.rules }

    var body: some View {
        Form {
            if let until = store.blockedUntil {
                Text("You can't change these while a block is running. It ends at \(until.ukTime).").bold()
            }
            Group {
                Section("Days") {
                    ForEach([2, 3, 4, 5, 6, 7, 1], id: \.self) { day in
                        Toggle(Calendar.current.weekdaySymbols[day - 1], isOn: Binding(
                            get: { draft.days.contains(day) },
                            set: { if $0 { draft.days.insert(day) } else { draft.days.remove(day) } }
                        ))
                        .tint(.green)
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
                    } else if let now = store.now, let end = rules.removedHoursEnd(now) {
                        Text("The hours you removed stay blocked until \(end.ukDayAndTime).")
                    } else {
                        Text("UK time. Adding hours works straight away. Removing them takes 24 hours.")
                    }
                }
            }
            .disabled(store.blockedUntil != nil)
        }
        .navigationTitle("Blocked hours")
    }

    private func save() {
        Task {
            // Checked again here so a block that has just started can't be edited away.
            guard let now = await TrustedTime.shared.now(), !rules.chosen || rules.blockedUntil(now) == nil else { return }
            store.rules.choose(draft, at: now)
            store.rules.save()
            await Reminders.refreshNudges()
        }
    }
}
