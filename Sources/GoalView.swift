import PhotosUI
import SwiftUI

/// Choosing what to save for. The person always sets the amount.
struct GoalView: View {
    /// Whether this replaces a finished goal, so its money isn't carried over.
    let startsFresh: Bool
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var picture = ""
    @State private var name = ""
    @State private var target = ""
    @State private var picking = false
    @State private var picked: PhotosPickerItem?
    @State private var photo: UIImage?
    @State private var problem = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 14) {
                        ForEach(GoalPicture.presets) { preset in
                            Button {
                                // A name they typed themselves is kept.
                                if name.isEmpty || GoalPicture.presets.contains(where: { $0.name == name }) { name = preset.name }
                                picture = preset.id
                            } label: {
                                tile(GoalPicture.image(preset.id), preset.name, chosen: picture == preset.id)
                            }
                        }
                        Button { picking = true } label: {
                            tile(photo, photo == nil ? "Use my own photo" : "My photo", chosen: picture == GoalPicture.own)
                        }
                        .photosPicker(isPresented: $picking, selection: $picked, matching: .images)
                    }
                    .buttonStyle(.plain)

                    field("What it is", "A weekend away", text: $name)
                    VStack(alignment: .leading, spacing: 6) {
                        field("What it costs, in pounds", "Your amount", text: $target).keyboardType(.decimalPad)
                        Text("Only money you say you've put aside counts towards this.").font(.app(15))
                    }
                    if !problem.isEmpty { Text(problem).font(.app(16, .bold)).foregroundStyle(.red) }
                    Button("Save", action: save)
                        .buttonStyle(MainButton())
                        .disabled(picture.isEmpty || name.trimmingCharacters(in: .whitespaces).isEmpty || (Double(typed: target) ?? 0) <= 0)
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .foregroundStyle(Color.ink)
            .navigationTitle("What are you saving for?")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Close") { dismiss() } }
        }
        .onAppear {
            photo = GoalPicture.image(GoalPicture.own)
            let goal = store.savings.goal
            guard goal.isSet, !startsFresh else { return }
            (picture, name, target) = (goal.picture, goal.name, String(format: "%g", goal.target))
        }
        .onChange(of: picked) {
            Task {
                guard let data = try? await picked?.loadTransferable(type: Data.self), let image = UIImage(data: data) else {
                    if picked != nil { problem = "That photo wouldn't open. Try another." }
                    return
                }
                problem = ""
                photo = image
                picture = GoalPicture.own
            }
        }
    }

    private func tile(_ image: UIImage?, _ name: String, chosen: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Color(white: 0.9)
                .aspectRatio(0.82, contentMode: .fit)
                .overlay {
                    if let image {
                        Image(uiImage: image).resizable().scaledToFill()
                    } else {
                        Image(systemName: "camera").font(.title)
                    }
                }
                .clipShape(.rect(cornerRadius: 16))
                .overlay { if chosen { RoundedRectangle(cornerRadius: 16).strokeBorder(Color.ink, lineWidth: 4) } }
            Text(name).font(.app(15, chosen ? .bold : .medium)).frame(maxHeight: .infinity, alignment: .top)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityAddTraits(chosen ? [.isButton, .isSelected] : .isButton)
    }

    private func field(_ title: String, _ hint: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.app(16, .bold))
            TextField(hint, text: text)
                .font(.app(20))
                .padding(14)
                .background(Color(white: 0.95), in: .rect(cornerRadius: 14))
                .accessibilityLabel(title)
        }
    }

    private func save() {
        guard let amount = Double(typed: target) else { return }
        if picture == GoalPicture.own, picked != nil {
            guard let data = photo?.forKeeping() else { return }
            do {
                try FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
                try data.write(to: GoalPicture.ownPhoto, options: .atomic)
                try GoalPicture.ownPhoto.leaveOutOfBackups()
            } catch {
                problem = "Your photo couldn't be saved. Check your iPhone has space."
                return
            }
        }
        store.change { savings in
            savings.goal.name = name.trimmingCharacters(in: .whitespaces)
            savings.goal.target = amount
            savings.goal.picture = picture
            if startsFresh { savings.goal.started = store.now ?? .now }
        }
        dismiss()
    }
}

extension UIImage {
    /// Small enough to keep hundreds, and without the place and time a camera adds.
    func forKeeping() -> Data? {
        let scale = min(1, 1600 / max(size.width, size.height))
        let target = CGSize(width: size.width * scale, height: size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: target, format: format)
            .image { _ in draw(in: CGRect(origin: .zero, size: target)) }
            .jpegData(compressionQuality: 0.8)
    }
}
