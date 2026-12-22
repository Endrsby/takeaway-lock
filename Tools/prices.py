"""Makes Sources/Prices.swift from the ONS price quotes CSV.

Usage: python3 Tools/prices.py <price quotes CSV> "November 2026"
Download the CSV from https://www.ons.gov.uk/economy/inflationandpriceindices/datasets/consumerpriceindicescpiandretailpricesindexrpiitemindicesandpricequotes
"""
import csv
import statistics
import sys
from collections import defaultdict
from pathlib import Path

ITEMS = {
    "220318": "Indian", "220319": "Chinese", "220316": "Pizza", "220301": "Fish and chips",
    "220323": "Kebab", "220326": "Chicken and chips", "220328": "Burger",
}
REGIONS = {
    2: "London", 3: "South East", 4: "South West", 5: "East Anglia", 6: "East Midlands", 7: "West Midlands",
    8: "Yorkshire and the Humber", 9: "North West", 10: "North", 11: "Wales", 12: "Scotland", 13: "Northern Ireland",
}
# With fewer shops than this in a region, the UK figure is used instead.
FEWEST = 8

path, month = sys.argv[1:]
quotes = defaultdict(list)
with open(path) as file:
    for row in csv.DictReader(file):
        if row["CS_ID"] in ITEMS and row["VALIDITY"] == "True":
            price = float(row["PRICE"])
            quotes[row["CS_ID"], 0].append(price)
            quotes[row["CS_ID"], int(row["REGION"])].append(price)

lines = []
for item, name in ITEMS.items():
    regional = [
        f'"{region}": {statistics.median(quotes[item, code]):.2f}'
        for code, region in REGIONS.items() if len(quotes[item, code]) >= FEWEST
    ]
    lines.append(f'        "{name}": ({statistics.median(quotes[item, 0]):.2f}, [{", ".join(regional)}]),')

names = lambda values: ", ".join(f'"{value}"' for value in values)
Path(__file__).parent.parent.joinpath("Sources/Prices.swift").write_text(f'''// Made by Tools/prices.py. Don't edit by hand.

/// Typical (median) price of one person's takeaway main, from shops visited by the Office for National Statistics.
enum Prices {{
    static let source = "Typical price of one main, from about 120 to 320 shops per takeaway across the UK, {month}. It leaves out sides, drinks and delivery. Where a region had fewer than {FEWEST} shops, it shows the UK price. Contains Office for National Statistics data, Open Government Licence v3.0."

    static let regions = [{names(["All UK", *REGIONS.values()])}]
    static let cuisines = [{names(ITEMS.values())}]

    /// The price, and whether it is for that region or the UK as a whole.
    static func typical(_ cuisine: String, in region: String) -> (price: Double, regional: Bool) {{
        guard let row = table[cuisine] else {{ return (0, false) }}
        if let price = row.regions[region] {{ return (price, true) }}
        return (row.uk, false)
    }}

    private static let table: [String: (uk: Double, regions: [String: Double])] = [
{chr(10).join(lines)}
    ]
}}
''')
