import SwiftUI

/// The thing being saved for. It starts grey, and colour rises up it as money is put aside.
struct GoalPicture: View {
    struct Preset: Identifiable {
        let id: String
        let name: String
    }

    static let presets = [
        Preset(id: "weekend", name: "A weekend away"),
        Preset(id: "concert", name: "Concert tickets"),
        Preset(id: "headphones", name: "New headphones"),
        Preset(id: "shoes", name: "New shoes"),
        Preset(id: "coat", name: "A new coat"),
        Preset(id: "bag", name: "A new bag"),
    ]
    static let own = "own"
    static let ownPhoto = URL.applicationSupportDirectory.appending(path: "goal.jpg")

    static func image(_ picture: String) -> UIImage? {
        if picture == own { return UIImage(contentsOfFile: ownPhoto.path(percentEncoded: false)) }
        return UIImage(named: "goal-\(picture).png") ?? UIImage(named: "goal-weekend.png")
    }

    let picture: String
    let progress: Double
    var label: String?
    /// How much of the bottom is hidden behind the panel.
    var covered: CGFloat = 30

    @State private var image: UIImage?
    @State private var shown = 0.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            let height = geo.size.height
            let line = max(0, height - covered) * (1 - shown)
            ZStack(alignment: .topTrailing) {
                photo(geo.size).grayscale(1).contrast(0.62).brightness(0.14)
                photo(geo.size)
                    .mask(alignment: .bottom) { Rectangle().frame(height: shown > 0 ? height - line : 0) }
                if picture == Self.own {
                    // Someone's own photo may be dark or busy where the words go.
                    LinearGradient(colors: [.white.opacity(0.85), .white.opacity(0)], startPoint: .top, endPoint: .bottom)
                        .frame(height: 230)
                }
                if shown > 0, shown < 1 {
                    Rectangle().fill(.white).frame(height: 3).offset(y: line - 1.5)
                }
                if let label {
                    Text(label)
                        .font(.app(17, .bold))
                        .foregroundStyle(Color.ink)
                        .padding(.horizontal, 15)
                        .padding(.vertical, 8)
                        .background(.white, in: .capsule)
                        .padding(.trailing, 18)
                        .offset(y: min(max(line - 19, 180), max(0, height - covered - 52)))
                }
            }
        }
        .accessibilityElement(children: .combine)
        .task(id: picture) { image = Self.image(picture) }
        .onAppear { rise() }
        .onChange(of: progress) { rise() }
    }

    private func photo(_ size: CGSize) -> some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Color(white: 0.85)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .top)
        .clipped()
    }

    private func rise() {
        withAnimation(reduceMotion ? nil : .easeOut(duration: 1.2)) { shown = progress }
    }
}

/// A full-screen picture with words at the top and a panel over the bottom.
struct PictureScreen<Header: View, Panel: View>: View {
    let goal: Savings.Goal
    let progress: Double
    var label: String?
    var panelColor = Color.white
    @ViewBuilder let header: Header
    @ViewBuilder let panel: Panel

    var body: some View {
        GeometryReader { geo in
            ScrollView {
                VStack(spacing: -30) {
                    GoalPicture(picture: goal.picture, progress: progress, label: label)
                        .frame(minHeight: 380, maxHeight: .infinity)
                        .overlay(alignment: .topLeading) {
                            header
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 28)
                                .padding(.top, geo.safeAreaInsets.top + 10)
                        }
                    panel
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 28)
                        .padding(.top, 24)
                        .padding(.bottom, max(12, geo.safeAreaInsets.bottom))
                        .background(panelColor, in: .rect(topLeadingRadius: 30, topTrailingRadius: 30))
                }
                .frame(minHeight: geo.size.height + geo.safeAreaInsets.top + geo.safeAreaInsets.bottom)
            }
            .scrollBounceBehavior(.basedOnSize)
            .ignoresSafeArea()
        }
        .background(panelColor)
        .foregroundStyle(Color.ink)
    }
}
