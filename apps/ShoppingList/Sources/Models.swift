import Foundation
import SwiftData

@Model
final class ShopList {
    var name: String = ""
    var sortOrder: Int = 0
    var createdAt: Date = Date.now
    @Relationship(deleteRule: .cascade, inverse: \ShopItem.list)
    var items: [ShopItem] = []

    init(name: String, sortOrder: Int, createdAt: Date = .now) {
        self.name = name
        self.sortOrder = sortOrder
        self.createdAt = createdAt
    }

    /// Items still to buy, in the order they were added.
    var itemsToBuy: [ShopItem] {
        items.filter { !$0.isBought }.sorted { $0.addedAt < $1.addedAt }
    }

    /// Items already in the cart, the most recent first.
    var itemsInCart: [ShopItem] {
        items.filter(\.isBought).sorted { ($0.boughtAt ?? .distantPast) > ($1.boughtAt ?? .distantPast) }
    }
}

@Model
final class ShopItem {
    var name: String = ""
    var quantity: String = ""
    var isBought: Bool = false
    var addedAt: Date = Date.now
    var boughtAt: Date?
    var list: ShopList?

    init(name: String, quantity: String = "", addedAt: Date = .now) {
        self.name = name
        self.quantity = quantity
        self.addedAt = addedAt
    }
}

/// Remembers how often a product was added, for suggestions.
@Model
final class FrequentItem {
    @Attribute(.unique) var key: String = ""
    var name: String = ""
    var timesAdded: Int = 0
    var lastAdded: Date = Date.now

    init(key: String, name: String, timesAdded: Int, lastAdded: Date) {
        self.key = key
        self.name = name
        self.timesAdded = timesAdded
        self.lastAdded = lastAdded
    }
}
