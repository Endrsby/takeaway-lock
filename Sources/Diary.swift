import Foundation

struct Meal: Codable, Equatable, Identifiable {
    var id = UUID()
    var date: Date
    var name = ""
}

/// The meals the person has photographed. Everything is kept in one folder on the phone,
/// which is left out of backups, so the photos never go anywhere unless the person saves copies.
struct Diary {
    let folder: URL

    static let shared = Diary(folder: .applicationSupportDirectory.appending(path: "Meals"))

    private var list: URL { folder.appending(path: "meals.json") }

    func photo(_ meal: Meal) -> URL { folder.appending(path: "\(meal.id).jpg") }

    /// Newest first.
    func all() -> [Meal] {
        guard let data = try? Data(contentsOf: list),
              let meals = try? JSONDecoder().decode([Meal].self, from: data) else { return [] }
        return meals.sorted { $0.date > $1.date }
    }

    func add(_ meal: Meal, photo: Data) throws {
        try prepare()
        try photo.write(to: self.photo(meal), options: .atomic)
        try save(all() + [meal])
    }

    func update(_ meal: Meal) throws {
        try save(all().map { $0.id == meal.id ? meal : $0 })
    }

    func remove(_ meal: Meal) throws {
        try save(all().filter { $0.id != meal.id })
        try FileManager.default.removeItem(at: photo(meal))
    }

    private func save(_ meals: [Meal]) throws {
        try JSONEncoder().encode(meals).write(to: list, options: .atomic)
    }

    private func prepare() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try folder.leaveOutOfBackups()
    }
}

extension URL {
    func leaveOutOfBackups() throws {
        var url = self
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try url.setResourceValues(values)
    }
}
