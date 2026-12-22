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
            Button("Usual order: \(order.price.pounds)") { choosing = true }
                .sheet(isPresented: $choosing) { UsualOrderView(order: $order) }
            Button("I had a takeaway") { confirming = true }
                .confirmationDialog("Start your days again from today?", isPresented: $confirming, titleVisibility: .visible) {
                    Button("Yes, start again") {
                        savings.hadTakeaway(now, cost: order.price)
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

struct UsualOrderView: View {
    @Binding var order: UsualOrder
    @State private var own = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Region", selection: $order.region) {
                        ForEach(Prices.regions, id: \.self) { Text($0) }
                    }
                    Picker("Takeaway", selection: $order.cuisine) {
                        ForEach(Prices.cuisines, id: \.self) { Text($0) }
                    }
                }
                Section("Typical prices") {
                    ForEach(Prices.cuisines, id: \.self) { cuisine in
                        let typical = Prices.typical(cuisine, in: order.region)
                        LabeledContent(typical.regional || order.region == Prices.regions[0] ? cuisine : "\(cuisine) (UK)", value: typical.price.pounds)
                    }
                }
                Section {
                    TextField("My usual order, in pounds", text: $own)
                        .keyboardType(.decimalPad)
                } header: {
                    Text("Or use your own")
                } footer: {
                    Text(Prices.source)
                }
            }
            .navigationTitle("Usual order")
            .toolbar { Button("Done") { dismiss() } }
            .onAppear { own = order.own.map { String(format: "%.2f", $0) } ?? "" }
            .onChange(of: own) {
                let value = Double(own.replacingOccurrences(of: ",", with: "."))
                order.own = value.flatMap { $0 > 0 && $0 < 1000 ? $0 : nil }
            }
            .onChange(of: order) { order.save() }
        }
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
