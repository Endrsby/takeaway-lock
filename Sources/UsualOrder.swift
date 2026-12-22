import Foundation

/// How much staying in saves: the takeaway they'd have ordered, less making dinner at home.
struct UsualOrder: Codable, Equatable {
    /// UK households spent £33.63 per person a week on food and drink at home (Defra, Family Food, year to March 2025).
    /// Shared over 21 meals that is about £1.60, which is probably low for a dinner, so it can be changed.
    static let typicalHomeMeal = 1.6

    var region = Prices.regions[0]
    var cuisine = Prices.cuisines[0]
    var people = 1
    /// What a whole order really came to, fees included. Always wins over the typical price.
    var lastOrder: Double?
    /// For one person.
    var homeMeal = typicalHomeMeal

    /// How the blocked screen names it: "This, or a curry?"
    var craving: String {
        [
            "Indian": "a curry", "Chinese": "a Chinese", "Pizza": "a pizza", "Fish and chips": "fish and chips",
            "Kebab": "a kebab", "Chicken and chips": "chicken and chips", "Burger": "a burger",
        ][cuisine] ?? "a takeaway"
    }

    /// One main, for one person.
    var typical: Double { Prices.typical(cuisine, in: region).price }
    var takeaway: Double { lastOrder ?? typical * Double(people) }
    var home: Double { homeMeal * Double(people) }
    var saving: Double { max(0, takeaway - home) }
}

extension UsualOrder {
    private static let key = "usualOrder"

    static func load() -> UsualOrder {
        guard let data = UserDefaults.standard.data(forKey: key),
              let saved = try? JSONDecoder().decode(UsualOrder.self, from: data),
              Prices.regions.contains(saved.region), Prices.cuisines.contains(saved.cuisine)
        else { return UsualOrder() }
        return saved
    }

    func save() {
        if let data = try? JSONEncoder().encode(self) {
            UserDefaults.standard.set(data, forKey: Self.key)
        }
    }
}
