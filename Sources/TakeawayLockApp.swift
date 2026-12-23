import AppIntents
import SwiftUI

@main
struct TakeawayLockApp: App {
    @State private var store = Store()

    init() {
        TakeawayLockShortcuts.updateAppShortcutParameters()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .preferredColorScheme(.light)
                .tint(.ink)
        }
    }
}

struct RootView: View {
    enum Sheet: Identifiable {
        case goal(startsFresh: Bool), settings, diary, photograph, putAside, takeaway, web

        var id: String { "\(self)" }
    }

    @Environment(Store.self) private var store
    @State private var sheet: Sheet?
    /// Kept here so a page is still open after closing the browser.
    @State private var browser = Browser()
    /// Whether to show the goal and stamps during a block. The redirect always lands on the blocked screen.
    @State private var showsProgress = false
    @Environment(\.scenePhase) private var phase

    var body: some View {
        Group {
            if store.now == nil {
                VStack(spacing: 8) {
                    Text("Checking the real time").font(.app(24, .heavy))
                    Text("This needs the internet.").font(.app(17))
                }
                .foregroundStyle(Color.ink)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.block)
            } else if let until = store.blockedUntil {
                if showsProgress {
                    HomeView(sheet: $sheet, blocked: (until, { showsProgress = false }))
                } else {
                    BlockedView(until: until, showProgress: { showsProgress = true }, sheet: $sheet)
                }
            } else {
                HomeView(sheet: $sheet)
            }
        }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .goal(let startsFresh): GoalView(startsFresh: startsFresh)
            case .settings: SettingsView()
            case .diary: DiaryView()
            case .photograph: AddMealView()
            case .putAside: PutAsideView()
            case .takeaway: HadTakeawayView()
            case .web: BrowserView(browser: browser)
            }
        }
        .onChange(of: phase) { _, phase in if phase == .background { showsProgress = false } }
        // The redirect has to land on the blocked screen, not behind a web page.
        .onChange(of: store.lastCheck) { if case .web = sheet, store.blockedUntil != nil { sheet = nil } }
        .task { await store.keepUpToDate() }
        .task { await Reminders.ask() }
    }
}

struct SettingsIcon: View {
    @Binding var sheet: RootView.Sheet?

    var body: some View {
        Button { sheet = .settings } label: {
            Image(systemName: "slider.horizontal.3").font(.system(size: 21, weight: .semibold)).frame(width: 44, height: 44)
        }
        .foregroundStyle(Color.ink)
        .accessibilityLabel("Settings")
    }
}

extension Int {
    func of(_ one: String, _ many: String) -> String { "\(self) \(self == 1 ? one : many)" }
}

extension Date {
    var ukTime: String { ukFormat("HH:mm") }
    var ukDayAndTime: String { ukFormat("EEEE 'at' HH:mm") }
    var ukMonth: String { ukFormat("LLLL") }
    var ukDay: String { ukFormat("EEEE d") }

    private func ukFormat(_ format: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_GB")
        formatter.timeZone = TrustedTime.calendar.timeZone
        formatter.dateFormat = format
        return formatter.string(from: self)
    }
}
