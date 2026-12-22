// Made by Tools/prices.py. Don't edit by hand.

/// Typical (median) price of one person's takeaway main, from shops visited by the Office for National Statistics.
enum Prices {
    static let source = "Typical price of one main, from about 120 to 320 shops per takeaway across the UK, November 2026. It leaves out sides, drinks and delivery. Where a region had fewer than 8 shops, it shows the UK price. Contains Office for National Statistics data, Open Government Licence v3.0."

    static let regions = ["All UK", "London", "South East", "South West", "East Anglia", "East Midlands", "West Midlands", "Yorkshire and the Humber", "North West", "North", "Wales", "Scotland", "Northern Ireland"]
    static let cuisines = ["Indian", "Chinese", "Pizza", "Fish and chips", "Kebab", "Chicken and chips", "Burger"]

    /// The price, and whether it is for that region or the UK as a whole.
    static func typical(_ cuisine: String, in region: String) -> (price: Double, regional: Bool) {
        guard let row = table[cuisine] else { return (0, false) }
        if let price = row.regions[region] { return (price, true) }
        return (row.uk, false)
    }

    private static let table: [String: (uk: Double, regions: [String: Double])] = [
        "Indian": (10.16, ["London": 10.95, "South East": 10.50, "South West": 10.45, "East Anglia": 10.25, "East Midlands": 9.97, "West Midlands": 10.00, "Yorkshire and the Humber": 10.95, "North West": 9.93, "Scotland": 10.50]),
        "Chinese": (7.60, ["London": 11.00, "South East": 7.35, "South West": 7.70, "East Anglia": 7.20, "East Midlands": 7.50, "West Midlands": 7.50, "Yorkshire and the Humber": 7.80, "North West": 7.60, "Scotland": 8.25]),
        "Pizza": (10.30, ["London": 11.47, "South East": 10.10, "South West": 11.74, "East Anglia": 9.45, "East Midlands": 8.95, "West Midlands": 6.99, "Yorkshire and the Humber": 12.00, "North West": 11.60, "Scotland": 9.85]),
        "Fish and chips": (11.97, ["London": 14.00, "South East": 12.00, "South West": 11.53, "East Anglia": 12.10, "East Midlands": 9.95, "West Midlands": 11.88, "Yorkshire and the Humber": 10.57, "North West": 8.90, "Scotland": 12.22]),
        "Kebab": (8.20, ["London": 9.25, "South East": 8.50, "South West": 8.00, "East Anglia": 8.49, "East Midlands": 7.90, "West Midlands": 8.10, "Yorkshire and the Humber": 8.60, "North West": 7.00, "Scotland": 8.99]),
        "Chicken and chips": (8.00, ["London": 7.25, "South East": 9.40, "South West": 8.80, "East Anglia": 7.80, "East Midlands": 7.58, "West Midlands": 7.38, "Yorkshire and the Humber": 5.95, "North West": 7.00, "Scotland": 9.00]),
        "Burger": (5.30, ["London": 5.99, "South East": 5.50, "South West": 5.50, "East Anglia": 5.29, "East Midlands": 4.95, "West Midlands": 5.00, "Yorkshire and the Humber": 5.00, "North West": 4.70, "North": 5.30, "Wales": 5.25, "Scotland": 5.75, "Northern Ireland": 5.25]),
    ]
}
