import SwiftUI

extension Double {
    var pounds: String { formatted(.currency(code: "GBP").locale(Locale(identifier: "en_GB"))) }
}

/// Days without a takeaway and the money kept.
struct SavingsSection: View {
    let now: Date
    @State private var savings = Savings.load()
    @State private var order = UsualOrder.load()
    @State private var choosing = false
    @State private var confirming = false

    var body: some View {
        Section {
            LabeledContent("Days without a takeaway", value: "\(savings.days(now))")
            LabeledContent("Money saved, about", value: savings.total.pounds)
            Button("Each skipped takeaway saves about \(order.saving.pounds)") { choosing = true }
                .sheet(isPresented: $choosing) { UsualOrderView(order: $order) }
            Button("I had a takeaway") { confirming = true }
                .confirmationDialog("Start your days again from today?", isPresented: $confirming, titleVisibility: .visible) {
                    Button("Yes, start again") {
                        savings.hadTakeaway(now, cost: order.takeaway)
                        savings.save()
                    }
                }
        } footer: {
            Text("Counts one order for each day the redirect stops you.")
        }
        // Sheets go on the buttons: on a section, SwiftUI would repeat them for every row.
        .onAppear {
            savings = .load()
            savings.start(now)
            savings.save()
        }
    }
}

/// Shows how each saving is worked out, and lets every part of it be changed.
struct UsualOrderView: View {
    @Binding var order: UsualOrder
    @State private var lastOrder = ""
    @State private var homeMeal = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if let last = order.lastOrder {
                        LabeledContent("Your last order", value: last.pounds)
                    } else {
                        LabeledContent("\(order.cuisine), \(order.typical.pounds) x \(order.people)", value: order.takeaway.pounds)
                    }
                    LabeledContent("Less dinner at home, \(order.homeMeal.pounds) x \(order.people)", value: "-" + order.home.pounds)
                    LabeledContent("Saved each time, about", value: order.saving.pounds).bold()
                }
                Section {
                    Stepper("Ordering for \(order.people)", value: $order.people, in: 1...12)
                    amount("Total, in pounds", $lastOrder)
                } header: {
                    Text("What your last order came to")
                } footer: {
                    Text("This is the best figure to use. Look it up in Deliveroo, Uber Eats or Just Eat, fees included.")
                }
                Section {
                    Picker("Region", selection: $order.region) {
                        ForEach(Prices.regions, id: \.self) { Text($0) }
                    }
                    Picker("Takeaway", selection: $order.cuisine) {
                        ForEach(Prices.cuisines, id: \.self) { cuisine in
                            Text("\(cuisine), \(Prices.typical(cuisine, in: order.region).price.pounds)").tag(cuisine)
                        }
                    }
                } header: {
                    Text("Or use a typical price")
                } footer: {
                    Text(Prices.source)
                }
                Section {
                    amount("For one person, in pounds", $homeMeal)
                } header: {
                    Text("Dinner at home")
                } footer: {
                    Text("Starts at \(UsualOrder.typicalHomeMeal.pounds), a rough share of what UK households spend on food at home (Defra, year to March 2025). Dinner may cost you more.")
                }
            }
            .navigationTitle("What you save")
            .toolbar { Button("Done") { dismiss() } }
            .onAppear {
                lastOrder = order.lastOrder.map(Self.text) ?? ""
                homeMeal = Self.text(order.homeMeal)
            }
            .onChange(of: lastOrder) { order.lastOrder = Self.number(lastOrder).flatMap { $0 > 0 ? $0 : nil } }
            .onChange(of: homeMeal) { order.homeMeal = Self.number(homeMeal) ?? UsualOrder.typicalHomeMeal }
            .onChange(of: order) { order.save() }
        }
    }

    private func amount(_ title: String, _ text: Binding<String>) -> some View {
        TextField(title, text: text).keyboardType(.decimalPad)
    }

    private static func text(_ value: Double) -> String { String(format: "%.2f", value) }

    private static func number(_ text: String) -> Double? {
        Double(text.replacingOccurrences(of: ",", with: ".")).flatMap { (0..<1000).contains($0) ? $0 : nil }
    }
}

/// Shows whether the redirect runs when a delivery app opens.
struct RedirectTestView: View {
    private enum Result { case none, waiting, passed, failed }

    @State private var result = Result.none
    @Environment(\.scenePhase) private var phase

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            switch result {
            case .none:
                Button("Test the redirect") {
                    RedirectTest.start()
                    result = .waiting
                }
            case .waiting:
                Text("Now open Deliveroo, then come back here.")
            case .passed:
                Text("The redirect is working.").bold()
            case .failed:
                Text("The redirect didn't run.").bold()
                Text("If you opened Deliveroo, it has stopped. Check that Date & Time is set automatically. Restart your iPhone and wait 5 minutes. If it still fails, delete the automation in Shortcuts and make it again.")
                Button("Test again") {
                    RedirectTest.start()
                    result = .waiting
                }
            }
        }
        .onAppear { if RedirectTest.isRunning { result = .waiting; Task { await finish() } } }
        .onChange(of: phase) { _, phase in
            if phase == .active, result == .waiting { Task { await finish() } }
        }
    }

    private func finish() async {
        // The check can still be starting when the person comes back.
        for _ in 0..<6 where !RedirectTest.passed { try? await Task.sleep(for: .seconds(1)) }
        guard RedirectTest.isRunning else { return }
        result = RedirectTest.passed ? .passed : .failed
        RedirectTest.stop()
    }
}

/// When the free signature runs out, and whether the phone's clock has been changed.
struct HealthNotes: View {
    let now: Date

    var body: some View {
        if abs(now.timeIntervalSinceNow) > 300 {
            Text("Your iPhone's clock is wrong. Turn on Set Automatically in Settings > General > Date & Time, then test the redirect.").bold()
        }
        if let expires = Signing.expires {
            Text("Refresh in Sideloadly before \(expires.formatted(.dateTime.weekday(.wide).day().month().hour().minute())).")
        }
    }
}
