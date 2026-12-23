import SwiftUI

struct HomeView: View {
    @Environment(Store.self) private var store
    @Binding var sheet: RootView.Sheet?
    /// Set when this was opened from the blocked screen, with the way back.
    var blocked: (until: Date, back: () -> Void)?

    private var savings: Savings { store.savings }
    private var now: Date { store.now ?? .now }
    private var done: Bool { savings.goal.isSet && savings.progress >= 1 }

    var body: some View {
        PictureScreen(
            goal: savings.goal,
            progress: savings.progress,
            label: savings.goal.isSet ? "\(savings.totalPutAside.shortPounds) put aside" : nil
        ) {
            VStack(alignment: .leading, spacing: 6) {
            if let blocked {
                Button { blocked.back() } label: { Label("Blocked until \(blocked.until.ukTime)", systemImage: "chevron.left").font(.app(18, .bold)) }
                    .buttonStyle(.plain)
                    .frame(minHeight: 44)
            }
            HStack(alignment: .top) {
                Button { sheet = .goal(startsFresh: false) } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(savings.goal.isSet ? savings.goal.name : "What are you saving for?")
                            .font(.app(31, .heavy)).multilineTextAlignment(.leading)
                        if savings.goal.isSet {
                            Text(done ? "You've got there" : "\(savings.toGo.shortPounds) to go").font(.app(18))
                        }
                    }
                }
                .buttonStyle(.plain)
                Spacer()
                SettingsIcon(sheet: $sheet)
            }
            }
        } panel: {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 24) {
                    figure(savings.days(now).of("day", "days"), "without a takeaway")
                    figure(savings.spent(inMonthOf: now).shortPounds, "spent on takeaways in \(now.ukMonth)")
                }
                StampCard(sheet: $sheet).padding(.vertical, 6)
                if !savings.goal.isSet {
                    Button("Choose a goal") { sheet = .goal(startsFresh: false) }.buttonStyle(MainButton())
                } else if done {
                    Button("Start a new goal") { sheet = .goal(startsFresh: true) }.buttonStyle(MainButton())
                } else if savings.waitingCount > 0 {
                    Text("You skipped \(savings.waitingCount.of("takeaway", "takeaways")). That's about \(savings.waiting.shortPounds) you haven't put aside yet.")
                        .font(.app(16)).fixedSize(horizontal: false, vertical: true)
                    Button("Put money aside") { sheet = .putAside }.buttonStyle(MainButton())
                } else {
                    Button("Photograph a meal") { sheet = .photograph }.buttonStyle(MainButton())
                }
                // The estimate above already says so when there is a goal.
                SkippedButton(saysWhenCounted: !savings.goal.isSet)
                HStack {
                    Button("Meal diary") { sheet = .diary }
                    Button("I had a takeaway") { sheet = .takeaway }
                }
                .buttonStyle(TextButton())
                Button("Browse the web") { sheet = .web }.buttonStyle(TextButton())
            }
        }
    }

    private func figure(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.app(25, .heavy))
            Text(label).font(.app(15)).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Counts a skipped takeaway. The redirect does this too, but nothing depends on it running.
private struct SkippedButton: View {
    let saysWhenCounted: Bool
    @Environment(Store.self) private var store

    var body: some View {
        let now = store.now ?? .now
        if !store.savings.counted(now) {
            Button("I skipped a takeaway") { store.change { $0.avoid(now, price: store.order.saving) } }
                .buttonStyle(TextButton())
        } else if saysWhenCounted {
            Text("Today's skipped takeaway is counted.").font(.app(16)).frame(maxWidth: .infinity)
        }
    }
}

/// A stamp for every meal photographed, ten to a card. The next empty place takes a photo.
private struct StampCard: View {
    static let size = 10

    @Environment(Store.self) private var store
    @Binding var sheet: RootView.Sheet?

    var body: some View {
        let onCard = store.meals.count % Self.size
        // Oldest first, so the card fills from the top left.
        let stamps = Array(store.meals.prefix(onCard).reversed())
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("Home meals").font(.app(18, .bold))
                Spacer()
                Text(count(onCard)).font(.app(15))
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 5), spacing: 10) {
                ForEach(stamps) { meal in
                    Button { sheet = .diary } label: {
                        MealPhoto(meal: meal, side: 220)
                            .aspectRatio(1, contentMode: .fit)
                            .clipShape(.circle)
                            .padding(3)
                            .background(.white, in: .circle)
                    }
                    .accessibilityLabel("\(meal.name.isEmpty ? "Dinner" : meal.name), \(meal.date.ukDay)")
                }
                Button { sheet = .photograph } label: {
                    Circle().fill(.white)
                        .aspectRatio(1, contentMode: .fit)
                        .overlay { Image(systemName: "camera").font(.system(size: 18, weight: .semibold)) }
                }
                .accessibilityLabel("Add a stamp")
                ForEach(onCard + 1..<Self.size, id: \.self) { _ in
                    Circle().strokeBorder(Color.ink.opacity(0.25), style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                        .aspectRatio(1, contentMode: .fit)
                        .accessibilityHidden(true)
                }
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .background(Color(red: 0.91, green: 0.94, blue: 0.94), in: .rect(cornerRadius: 22))
    }

    private func count(_ onCard: Int) -> String {
        let full = store.meals.count / Self.size
        return full == 0 ? "\(onCard) of \(Self.size) stamps" : "\(onCard) of \(Self.size), \(full.of("full card", "full cards"))"
    }
}

struct BlockedView: View {
    let until: Date
    let showProgress: () -> Void
    @Environment(Store.self) private var store
    @Binding var sheet: RootView.Sheet?

    private var goal: Savings.Goal { store.savings.goal }

    var body: some View {
        PictureScreen(
            goal: goal,
            progress: store.savings.progress,
            label: goal.isSet ? "\(store.savings.totalPutAside.shortPounds) put aside" : nil,
            panelColor: .block
        ) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Blocked until \(until.ukTime)").font(.app(18, .bold))
                    Spacer()
                    SettingsIcon(sheet: $sheet)
                }
                Text(goal.isSet ? "This, or \(store.order.craving)?" : "No takeaway right now").font(.app(42, .heavy))
            }
        } panel: {
            VStack(alignment: .leading, spacing: 14) {
                Text(headline).font(.app(20, .bold)).fixedSize(horizontal: false, vertical: true)
                if !store.plan.realMeals.isEmpty {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("You could have").font(.app(16))
                        Text(store.plan.realMeals.formatted(.list(type: .or).locale(Locale(identifier: "en_GB")))).font(.app(20, .bold)).fixedSize(horizontal: false, vertical: true)
                    }
                }
                Button("Photograph dinner") { sheet = .photograph }.buttonStyle(MainButton())
                SkippedButton(saysWhenCounted: true)
                HStack {
                    if goal.isSet {
                        Button("Put money aside") { sheet = .putAside }
                    } else {
                        Button("Choose a goal") { sheet = .goal(startsFresh: false) }
                    }
                    Button("Goal and stamps") { showProgress() }
                }
                .buttonStyle(TextButton())
                Button("Browse the web") { sheet = .web }.buttonStyle(TextButton())
            }
        }
    }

    private var headline: String {
        if !store.plan.trimmedReason.isEmpty { return store.plan.trimmedReason }
        return "Staying in tonight keeps about \(store.order.saving.shortPounds) in your pocket."
    }
}
