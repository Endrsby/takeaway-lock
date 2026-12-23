import SwiftUI

struct SettingsView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var sheet: Sheet?

    private enum Sheet: Identifiable {
        case code, goal, order, plan
        var id: Self { self }
    }

    private var goal: Savings.Goal { store.savings.goal }

    var body: some View {
        @Bindable var store = store
        NavigationStack {
            List {
                Section("Blocking") {
                    NavigationLink { HoursView() } label: {
                        SettingsRow(icon: "clock", title: "Blocked days and hours", detail: store.rules.chosen ? store.rules.current.summary : "Not chosen yet")
                    }
                    .accessibilityIdentifier("Blocked days and hours")
                    row(.code, "lock", "Hidden passcode", codeDetail)
                }
                Section("Goal and money") {
                    row(.goal, "flag", "My goal", goal.isSet ? "\(goal.name), \(goal.target.shortPounds)" : "Not chosen yet")
                    row(.order, "tag", "What you save", "About \(store.order.saving.pounds) for each skipped takeaway")
                    NavigationLink { MoneyList() } label: {
                        SettingsRow(icon: "sterlingsign", title: "Money", detail: "\(store.savings.totalPutAside.shortPounds) put aside")
                    }
                }
                Section("Dinner") {
                    row(.plan, "fork.knife", "My reason, meals and nudge", store.plan.nudges ? "Nudge is on" : "Nudge is off")
                }
                Section("Redirect") {
                    RedirectTestView()
                    LabeledContent("Last check") { Text(store.lastCheck).multilineTextAlignment(.trailing) }
                    if let now = store.now { HealthNotes(now: now) }
                }
            }
            .font(.app(17))
            .foregroundStyle(Color.ink)
            .navigationTitle("Settings")
            .toolbar { Button("Close") { dismiss() } }
            .sheet(item: $sheet, onDismiss: { store.plan = .load() }) { sheet in
                switch sheet {
                case .code: HiddenCodeView()
                case .goal: GoalView(startsFresh: false)
                case .order: UsualOrderView(order: $store.order)
                case .plan: PlanView()
                }
            }
        }
    }

    private var codeDetail: String {
        guard let now = store.now, let code = LockedCode.all().first(where: { $0.opens > now && $0.status != .made }) else { return "Not locked" }
        return "Locked until \(code.opens.ukDayAndTime)"
    }

    /// Opens a sheet, but looks the same as the rows that open a page.
    private func row(_ target: Sheet, _ icon: String, _ title: String, _ detail: String) -> some View {
        Button { sheet = target } label: {
            HStack {
                SettingsRow(icon: icon, title: title, detail: detail)
                Spacer()
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary).accessibilityHidden(true)
            }
            .contentShape(.rect)
        }
        .accessibilityIdentifier(title)
    }
}

private struct SettingsRow: View {
    let icon: String
    let title: String
    let detail: String

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 32, height: 32)
                .background(Color.ink, in: .rect(cornerRadius: 9))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.app(17, .bold))
                Text(detail).font(.app(14)).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 3)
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
                    ForEach(Self.week, id: \.self) { day in
                        Toggle(Calendar.current.weekdaySymbols[day - 1], isOn: Binding(
                            get: { draft.days.contains(day) },
                            set: { if $0 { draft.days.insert(day) } else { draft.days.remove(day) } }
                        ))
                        .tint(.green)
                    }
                    Toggle("Different hours each day", isOn: $draft.separate).tint(.green)
                }
                if draft.separate {
                    ForEach(Self.week.filter(draft.days.contains), id: \.self) { day in
                        Section {
                            DatePicker("From", selection: own(day, \.start).asTime, displayedComponents: .hourAndMinute)
                            DatePicker("To", selection: own(day, \.end).asTime, displayedComponents: .hourAndMinute)
                        } header: {
                            Text(Calendar.current.weekdaySymbols[day - 1])
                        } footer: {
                            let hours = draft.hours(on: day)
                            if hours.end <= hours.start { Text("Ends on \(Calendar.current.weekdaySymbols[day % 7]).") }
                        }
                    }
                }
                Section {
                    if !draft.separate {
                        DatePicker("From", selection: $draft.start.asTime, displayedComponents: .hourAndMinute)
                        DatePicker("To", selection: $draft.end.asTime, displayedComponents: .hourAndMinute)
                    }
                    Button("Save", action: save).disabled(draft.matches(rules.current) && rules.chosen)
                } header: {
                    if !draft.separate { Text("Hours") }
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

    private static let week = [2, 3, 4, 5, 6, 7, 1]

    private func own(_ day: Int, _ time: WritableKeyPath<Schedule.Hours, Int>) -> Binding<Int> {
        Binding(
            get: { draft.hours(on: day)[keyPath: time] },
            set: {
                var hours = draft.hours(on: day)
                hours[keyPath: time] = $0
                draft.own?[day] = hours
            }
        )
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
