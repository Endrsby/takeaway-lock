import SwiftUI

extension Binding where Value == Int {
    /// Minutes after midnight, as the date a time picker needs.
    @MainActor var asTime: Binding<Date> {
        let calendar = Calendar.current
        return Binding<Date>(
            get: { calendar.date(bySettingHour: wrappedValue / 60, minute: wrappedValue % 60, second: 0, of: .now) ?? .now },
            set: {
                let parts = calendar.dateComponents([.hour, .minute], from: $0)
                wrappedValue = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
            }
        )
    }
}

/// Where the person types their reason and meals, and picks when to be nudged.
struct PlanView: View {
    @State private var plan = Plan.load()
    private let schedule = Rules.load().current
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Why I'm stopping") {
                    TextField("My reason", text: $plan.reason, axis: .vertical)
                }
                Section {
                    ForEach(plan.meals.indices, id: \.self) { index in
                        TextField("Meal \(index + 1)", text: $plan.meals[index])
                    }
                } header: {
                    Text("Easy meals I have in")
                } footer: {
                    Text("Your reason and meals show on the yellow screen.")
                }
                Section {
                    Toggle("Ask me what's for dinner", isOn: $plan.nudges)
                    if plan.nudges {
                        DatePicker("At", selection: Binding(
                            get: { plan.nudgeTime(for: schedule) },
                            set: { plan.chosenTime = $0 }
                        ).asTime, displayedComponents: .hourAndMinute)
                    }
                } footer: {
                    Text("You get a notification on the days you've blocked.")
                }
            }
            .navigationTitle("My plan")
            .toolbar { Button("Done") { dismiss() } }
            .onChange(of: plan) { plan.save() }
            .onDisappear { Task { await Reminders.refreshNudges() } }
        }
    }
}
