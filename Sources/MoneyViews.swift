import SwiftUI

/// Records money the person has moved themselves.
struct PutAsideView: View {
    @Environment(Store.self) private var store

    var body: some View {
        AmountView(
            title: "Put money aside",
            note: "Move it to your savings in your bank app first. This app can't move money, it only keeps count.",
            button: "I've put it aside",
            suggested: store.savings.waiting > 0 ? store.savings.waiting : store.order.saving
        ) { amount in
            store.change { $0.putAside(amount, at: store.now ?? .now) }
        }
    }
}

struct HadTakeawayView: View {
    @Environment(Store.self) private var store

    var body: some View {
        AmountView(
            title: "I had a takeaway",
            note: "It happens. Your days start again from today, and the money you've put aside stays.",
            button: "Save",
            suggested: store.order.takeaway
        ) { amount in
            store.change { $0.hadTakeaway(store.now ?? .now, cost: amount) }
        }
    }
}

private struct AmountView: View {
    let title: String
    let note: String
    let button: String
    let suggested: Double
    let action: (Double) -> Void
    @State private var text = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 20) {
                Text(title).font(.app(31, .heavy))
                HStack(spacing: 4) {
                    Text("£")
                    TextField("0", text: $text).keyboardType(.decimalPad).accessibilityLabel("Amount in pounds")
                }
                .font(.app(52, .heavy))
                Text(note).font(.app(17))
                Button(button) {
                    action(Double(typed: text) ?? 0)
                    dismiss()
                }
                .buttonStyle(MainButton())
                .disabled((Double(typed: text) ?? 0) <= 0)
                Spacer()
            }
            .padding(28)
            .foregroundStyle(Color.ink)
            .toolbar { Button("Close") { dismiss() } }
        }
        .presentationDetents([.medium, .large])
        .onAppear { text = String(format: "%.2f", suggested) }
    }
}

/// Every amount entered, so mistakes can be taken out.
struct MoneyList: View {
    @Environment(Store.self) private var store

    var body: some View {
        List {
            section("Put aside", store.savings.putAside)
            section("Spent on takeaways", store.savings.spent)
            skipped
        }
        .navigationTitle("Money")
        .toolbar { EditButton() }
    }

    private var skipped: some View {
        let days = store.savings.avoided.sorted { $0.key > $1.key }
        return Section("Skipped takeaways, estimated") {
            if days.isEmpty { Text("Nothing yet") }
            ForEach(days, id: \.key) { day, price in
                LabeledContent("\(day.ukDay) \(day.ukMonth)", value: "about \(price.pounds)")
            }
            .onDelete { offsets in
                store.change { savings in offsets.forEach { savings.uncount(days[$0].key) } }
            }
        }
    }

    private func section(_ title: String, _ entries: [Savings.Entry]) -> some View {
        Section(title) {
            if entries.isEmpty { Text("Nothing yet") }
            ForEach(entries.reversed()) { entry in
                LabeledContent("\(entry.date.ukDay) \(entry.date.ukMonth)", value: entry.amount.pounds)
            }
            .onDelete { offsets in
                let newestFirst = Array(entries.reversed())
                store.change { savings in offsets.forEach { savings.remove(newestFirst[$0]) } }
            }
        }
    }
}
