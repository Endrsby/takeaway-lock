import Photos
import PhotosUI
import SwiftUI

struct DiaryView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var adding = false
    @State private var message = ""

    private var months: [(first: Date, meals: [Meal])] {
        Dictionary(grouping: store.meals) { TrustedTime.calendar.dateInterval(of: .month, for: $0.date)?.start ?? $0.date }
            .map { ($0.key, $0.value) }
            .sorted { $0.first > $1.first }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 32) {
                    if store.meals.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("No meals yet").font(.app(31, .heavy))
                            Text("Photograph something you've made and it shows up here.").font(.app(17))
                        }
                    }
                    ForEach(months, id: \.first) { month in
                        VStack(alignment: .leading, spacing: 14) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(month.first.ukMonth).font(.app(31, .heavy))
                                Text("\(month.meals.count.of("home meal", "home meals")), \(store.savings.takeaways(inMonthOf: month.first).of("takeaway", "takeaways"))")
                                    .font(.app(17))
                            }
                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 18) {
                                ForEach(month.meals) { meal in
                                    NavigationLink { MealView(meal: meal) } label: { tile(meal) }.buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    Text("Photos stay on this iPhone and aren't backed up. If you delete the app, they're gone.").font(.app(15))
                }
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .safeAreaInset(edge: .bottom) {
                Button("Photograph a meal") { adding = true }.buttonStyle(MainButton()).padding(.horizontal, 24).padding(.vertical, 10).background(.white)
            }
            .foregroundStyle(Color.ink)
            .toolbar {
                if !store.meals.isEmpty {
                    ToolbarItem(placement: .topBarLeading) { Button("Save all to Photos") { saveAll() } }
                }
                ToolbarItem(placement: .topBarTrailing) { Button("Close") { dismiss() } }
            }
            .sheet(isPresented: $adding) { AddMealView() }
            .alert(message, isPresented: Binding(get: { !message.isEmpty }, set: { if !$0 { message = "" } })) { Button("OK") {} }
        }
    }

    private func tile(_ meal: Meal) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            MealPhoto(meal: meal, side: 500)
                .frame(maxWidth: .infinity).frame(height: 132)
                .clipShape(.rect(cornerRadius: 16))
                .padding(.bottom, 5)
            Text(meal.name.isEmpty ? "Dinner" : meal.name).font(.app(16, .bold)).lineLimit(2)
            Text(meal.date.ukDay).font(.app(14))
        }
        .accessibilityElement(children: .combine)
    }

    private func saveAll() {
        let photos = store.meals.map { Diary.shared.photo($0) }
        Task { message = await PhotoSaver.save(photos) }
    }
}

struct MealPhoto: View {
    let meal: Meal
    /// The longest side to load, in pixels.
    let side: CGFloat
    @State private var image: UIImage?

    var body: some View {
        Color(white: 0.92)
            .overlay { if let image { Image(uiImage: image).resizable().scaledToFill() } }
            .clipped()
            .task(id: meal.id) {
                let full = UIImage(contentsOfFile: Diary.shared.photo(meal).path(percentEncoded: false))
                guard let size = full?.size else { return }
                let scale = min(1, side / max(size.width, size.height))
                image = await full?.byPreparingThumbnail(ofSize: CGSize(width: size.width * scale, height: size.height * scale))
            }
    }
}

struct MealView: View {
    @State var meal: Meal
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var message = ""
    @State private var deleting = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                MealPhoto(meal: meal, side: 1600).aspectRatio(1, contentMode: .fit).clipShape(.rect(cornerRadius: 20))
                TextField("What was it?", text: $meal.name).font(.app(25, .heavy))
                Text("\(meal.date.ukDay) \(meal.date.ukMonth)").font(.app(17))
                Button("Save to Photos") {
                    let photo = Diary.shared.photo(meal)
                    Task { message = await PhotoSaver.save([photo]) }
                }
                .buttonStyle(MainButton())
                Button("Delete") { deleting = true }
                    .buttonStyle(TextButton())
                    .confirmationDialog("Delete this meal and its photo?", isPresented: $deleting, titleVisibility: .visible) {
                        Button("Delete", role: .destructive) {
                            do {
                                try Diary.shared.remove(meal)
                                store.reloadMeals()
                                dismiss()
                            } catch { message = "It couldn't be deleted. Try again." }
                        }
                    }
                if !message.isEmpty { Text(message).font(.app(16, .bold)) }
            }
            .padding(24)
        }
        .foregroundStyle(Color.ink)
        .onChange(of: meal) {
            do {
                try Diary.shared.update(meal)
                store.reloadMeals()
            } catch { message = "The name couldn't be saved." }
        }
    }
}

struct AddMealView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var photo: UIImage?
    @State private var picked: PhotosPickerItem?
    @State private var usingCamera = false
    @State private var name = ""
    @State private var date = Date.now
    @State private var instead = false
    @State private var problem = ""

    private var alreadyCounted: Bool { store.savings.counted(date) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if let photo {
                        Color.clear.aspectRatio(1, contentMode: .fit)
                            .overlay { Image(uiImage: photo).resizable().scaledToFill() }
                            .clipShape(.rect(cornerRadius: 20))
                        TextField("What was it?", text: $name)
                            .font(.app(20))
                            .padding(14)
                            .background(Color(white: 0.95), in: .rect(cornerRadius: 14))
                        DatePicker("Eaten on", selection: $date, in: ...(store.now ?? .now), displayedComponents: .date).font(.app(17))
                        if alreadyCounted {
                            Text("That day already counts as a skipped takeaway.").font(.app(16))
                        } else {
                            Toggle("I'd have had a takeaway instead", isOn: $instead).font(.app(17))
                        }
                        Button("Save", action: save).buttonStyle(MainButton())
                    } else {
                        Text("Photograph your meal").font(.app(31, .heavy))
                        Text("It goes in your diary, on this iPhone only. If you missed one, you can choose an older photo.").font(.app(17))
                    }
                    if !problem.isEmpty { Text(problem).font(.app(16, .bold)).foregroundStyle(.red) }
                    if UIImagePickerController.isSourceTypeAvailable(.camera) {
                        if photo == nil {
                            Button("Take a photo") { usingCamera = true }.buttonStyle(MainButton())
                        } else {
                            Button("Take it again") { usingCamera = true }.buttonStyle(TextButton())
                        }
                    }
                    PhotosPicker("Choose from Photos", selection: $picked, matching: .images).buttonStyle(TextButton())
                }
                .padding(24)
            }
            .scrollDismissesKeyboard(.interactively)
            .foregroundStyle(Color.ink)
            .toolbar { Button("Close") { dismiss() } }
        }
        .fullScreenCover(isPresented: $usingCamera) { Camera(photo: $photo).ignoresSafeArea() }
        .onAppear { date = store.now ?? .now }
        .onChange(of: picked) {
            Task {
                guard let data = try? await picked?.loadTransferable(type: Data.self), let image = UIImage(data: data) else {
                    if picked != nil { problem = "That photo wouldn't open. Try another." }
                    return
                }
                problem = ""
                photo = image
            }
        }
    }

    private func save() {
        guard let data = photo?.forKeeping() else {
            problem = "That photo wouldn't save. Try another."
            return
        }
        do {
            try Diary.shared.add(Meal(date: date, name: name.trimmingCharacters(in: .whitespaces)), photo: data)
        } catch {
            problem = "Your meal couldn't be saved. Check your iPhone has space."
            return
        }
        store.reloadMeals()
        if instead, !alreadyCounted { store.change { $0.avoid(date, price: store.order.saving) } }
        dismiss()
    }
}

/// The iPhone's own camera screen.
private struct Camera: UIViewControllerRepresentable {
    @Binding var photo: UIImage?
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let camera = UIImagePickerController()
        camera.sourceType = .camera
        camera.delegate = context.coordinator
        return camera
    }

    func updateUIViewController(_ camera: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        private let parent: Camera

        init(_ parent: Camera) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            parent.photo = info[.originalImage] as? UIImage
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { parent.dismiss() }
    }
}

/// Copies photos to the Photos app. Outside the main actor because Photos calls back on its own thread.
enum PhotoSaver {
    nonisolated static func save(_ photos: [URL]) async -> String {
        let access = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard access == .authorized || access == .limited else {
            return "Allow Takeaway Lock to add photos in Settings, then try again."
        }
        do {
            try await PHPhotoLibrary.shared().performChanges { @Sendable in
                for photo in photos { PHAssetChangeRequest.creationRequestForAssetFromImage(atFileURL: photo) }
            }
            return photos.count == 1 ? "Saved to Photos." : "Saved \(photos.count) photos."
        } catch {
            return "They couldn't be saved. Try again."
        }
    }
}
