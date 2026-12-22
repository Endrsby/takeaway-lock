import Foundation

/// What the person would normally have spent, used to estimate the money saved.
struct UsualOrder: Codable, Equatable {
    var region = Prices.regions[0]
    var cuisine = Prices.cuisines[0]
    /// The person's own price, which always wins over the typical.
    var own: Double?

    var typical: Double { Prices.typical(cuisine, in: region).price }
    var price: Double { own ?? typical }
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
