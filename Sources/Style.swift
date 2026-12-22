import SwiftUI

enum AppWeight: String { case medium = "Medium", bold = "Bold", heavy = "ExtraBold" }

extension Font {
    /// The app's own typeface, which still follows the person's text size.
    static func app(_ size: CGFloat, _ weight: AppWeight = .medium) -> Font {
        .custom("SchibstedGrotesk-\(weight.rawValue)", size: size, relativeTo: size > 28 ? .largeTitle : .body)
    }
}

extension Color {
    static let ink = Color(red: 0.07, green: 0.137, blue: 0.169)
    static let block = Color(red: 1, green: 0.773, blue: 0.18)
}

/// The one main action on a screen.
struct MainButton: ButtonStyle {
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.app(18, .bold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 58)
            .background(Color.ink, in: .capsule)
            .opacity(configuration.isPressed ? 0.7 : enabled ? 1 : 0.35)
    }
}

struct TextButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.app(16, .bold))
            .foregroundStyle(Color.ink)
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(.rect)
            .opacity(configuration.isPressed ? 0.5 : 1)
    }
}

extension Double {
    var pounds: String { formatted(.currency(code: "GBP").locale(Locale(identifier: "en_GB"))) }

    /// Without the pence when there are none, for the big friendly figures.
    var shortPounds: String {
        formatted(.currency(code: "GBP").locale(Locale(identifier: "en_GB")).precision(.fractionLength(rounded() == self ? 0 : 2)))
    }

    /// Reads what someone typed as an amount of money.
    init?(typed text: String) {
        guard let value = Double(text.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)),
              (0..<1_000_000).contains(value) else { return nil }
        self = value
    }
}
