import Foundation
import SwiftData
import SwiftUI

/// Screens for App Store screenshots: launch with `-demoScreen N` (1…5).
enum DemoScreen: Int {
    case lists = 1
    case list
    case suggestions
    case editItem
    case darkList

    init?(arguments: [String]) {
        guard let index = arguments.firstIndex(of: "-demoScreen"),
              index + 1 < arguments.count,
              let number = Int(arguments[index + 1]) else { return nil }
        self.init(rawValue: number)
    }

    var colorScheme: ColorScheme {
        self == .darkList ? .dark : .light
    }
}

@MainActor
enum DemoData {
    static let editedItemName = "Avocados"
    static let typedPrefix = "B"

    /// Fills an in-memory store and returns the list the screen should open.
    static func fill(_ context: ModelContext, for screen: DemoScreen) -> ShopList? {
        let now = Date.now
        let groceries = makeList(
            "Groceries", order: 0, now: now, context: context,
            toBuy: [
                ("Avocados", "3"), ("Greek yogurt", "2 cups"), ("Sourdough bread", ""),
                ("Cherry tomatoes", "500 g"), ("Oat milk", "1 l"), ("Free-range eggs", "10"),
                ("Baby spinach", "1 bag"),
            ],
            inCart: [("Coffee beans", "250 g"), ("Lemons", "4"), ("Honey", "")]
        )
        let barbecue = makeList(
            "Weekend BBQ", order: 1, now: now, context: context,
            toBuy: [
                ("Chicken thighs", "1.5 kg"), ("Corn on the cob", "6"), ("Halloumi", "2 packs"),
                ("Sparkling water", "12 bottles"), ("Charcoal", "1 bag"), ("Fresh mint", ""),
            ],
            inCart: [("Paper plates", "30"), ("Watermelon", "1"), ("Limes", "6")]
        )
        makeList(
            "Pharmacy", order: 2, now: now, context: context,
            toBuy: [("Vitamin D", ""), ("Sunscreen SPF 50", "1"), ("Plasters", "1 box")],
            inCart: []
        )
        makeList(
            "Hardware Store", order: 3, now: now, context: context,
            toBuy: [("Light bulbs E27", "4"), ("Wood screws", "1 box")],
            inCart: [("Paint roller", ""), ("Masking tape", "2")]
        )
        makeList(
            "Birthday Party", order: 4, now: now, context: context,
            toBuy: [],
            inCart: [("Balloons", "20"), ("Candles", "12"), ("Cake", "1"), ("Napkins", "")]
        )

        let history: [(String, Int)] = [
            ("Bananas", 16), ("Butter", 12), ("Basil", 7), ("Blueberries", 6), ("Bell peppers", 5),
            ("Bagels", 3), ("Brown rice", 2), ("Oat milk", 14), ("Free-range eggs", 13),
            ("Avocados", 11), ("Sourdough bread", 10), ("Coffee beans", 9), ("Apples", 8),
            ("Cheddar", 6), ("Pasta", 5),
        ]
        for (offset, entry) in history.enumerated() {
            context.insert(FrequentItem(
                key: ItemText.key(entry.0),
                name: entry.0,
                timesAdded: entry.1,
                lastAdded: now.addingTimeInterval(Double(-offset) * 3600)
            ))
        }
        try? context.save()

        switch screen {
        case .lists:
            return nil
        case .list, .suggestions, .editItem:
            return groceries
        case .darkList:
            return barbecue
        }
    }

    @discardableResult
    private static func makeList(
        _ name: String,
        order: Int,
        now: Date,
        context: ModelContext,
        toBuy: [(String, String)],
        inCart: [(String, String)]
    ) -> ShopList {
        let list = ShopList(name: name, sortOrder: order)
        context.insert(list)
        for (index, entry) in (toBuy + inCart).enumerated() {
            let item = ShopItem(name: entry.0, quantity: entry.1, addedAt: now.addingTimeInterval(Double(index - 60) * 60))
            context.insert(item)
            list.items.append(item)
            if index >= toBuy.count {
                item.isBought = true
                item.boughtAt = now.addingTimeInterval(Double(-index) * 120)
            }
        }
        return list
    }
}
