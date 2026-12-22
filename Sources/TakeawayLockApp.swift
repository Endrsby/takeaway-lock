import AppIntents
import SwiftUI

@main
struct TakeawayLockApp: App {
    init() {
        TakeawayLockShortcuts.updateAppShortcutParameters()
    }

    var body: some Scene {
        WindowGroup {
            // Re-checks every second so the screen changes as soon as a block starts or ends.
            TimelineView(.periodic(from: .now, by: 1)) { context in
                RootView(now: context.date)
            }
        }
    }
}

struct RootView: View {
    let now: Date
    @State private var schedule = Schedule.load()

    var body: some View {
        if let until = schedule.blockedUntil(now) {
            BlockedView(until: until)
        } else {
            ScheduleView(saved: $schedule)
        }
    }
}

struct BlockedView: View {
    let until: Date

    var body: some View {
        VStack(spacing: 16) {
            Text("No takeaway right now").font(.largeTitle.bold())
            Text("Blocked until \(until.formatted(date: .omitted, time: .shortened))").font(.title2)
            Text("Last check: \(LastCheck.text)").font(.footnote).padding(.top, 24)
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
                    Text("You can't change these while a block is running.")
                }
                Button("Save") {
                    draft.save()
                    saved = draft
                }
                .disabled(draft == saved)
                Section("Last check") {
                    Text(LastCheck.text)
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
