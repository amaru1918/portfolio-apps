import Foundation
import SwiftData

enum ItemText {
    /// Trims the text and collapses inner whitespace to single spaces.
    static func clean(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    /// Case-insensitive key used to find the same product.
    static func key(_ text: String) -> String {
        clean(text).lowercased()
    }
}

struct SuggestionCandidate: Equatable, Sendable {
    var name: String
    var timesAdded: Int
    var lastAdded: Date
}

enum Suggestions {
    /// Products that match the typed text: names that start with it first, then the most frequent.
    static func make(query: String, from candidates: [SuggestionCandidate], excluding excludedNames: [String], limit: Int) -> [String] {
        let query = ItemText.clean(query)
        let excluded = Set(excludedNames.map(ItemText.key))
        var seen = Set<String>()
        let ranked = candidates.compactMap { candidate -> (candidate: SuggestionCandidate, rank: Int)? in
            let key = ItemText.key(candidate.name)
            guard !key.isEmpty, !excluded.contains(key), seen.insert(key).inserted else { return nil }
            guard let rank = matchRank(of: candidate.name, query: query) else { return nil }
            return (candidate, rank)
        }
        return ranked
            .sorted { lhs, rhs in
                if lhs.rank != rhs.rank { return lhs.rank < rhs.rank }
                if lhs.candidate.timesAdded != rhs.candidate.timesAdded {
                    return lhs.candidate.timesAdded > rhs.candidate.timesAdded
                }
                if lhs.candidate.lastAdded != rhs.candidate.lastAdded {
                    return lhs.candidate.lastAdded > rhs.candidate.lastAdded
                }
                return lhs.candidate.name.localizedStandardCompare(rhs.candidate.name) == .orderedAscending
            }
            .prefix(limit)
            .map { $0.candidate.name }
    }

    /// 0 — the name starts with the query, 1 — another word starts with it, nil — no match.
    static func matchRank(of name: String, query: String) -> Int? {
        guard !query.isEmpty else { return 0 }
        let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive, .anchored]
        if name.range(of: query, options: options) != nil { return 0 }
        let words = name.split { $0.isWhitespace || $0 == "-" || $0 == "," }
        for word in words.dropFirst() where word.range(of: query, options: options) != nil {
            return 1
        }
        return nil
    }
}

struct ShareLine: Equatable, Sendable {
    var name: String
    var quantity: String
}

enum ShareText {
    static func make(title: String, toBuy: [ShareLine], inCart: [ShareLine], inCartHeading: String) -> String {
        var lines = [ItemText.clean(title)]
        lines += toBuy.map { "• " + describe($0) }
        if !inCart.isEmpty {
            lines.append("")
            lines.append(inCartHeading)
            lines += inCart.map { "✓ " + describe($0) }
        }
        return lines.joined(separator: "\n")
    }

    static func describe(_ line: ShareLine) -> String {
        let name = ItemText.clean(line.name)
        let quantity = ItemText.clean(line.quantity)
        return quantity.isEmpty ? name : "\(name) — \(quantity)"
    }
}

enum Reorder {
    /// Same result as moving rows in a SwiftUI list.
    static func moving<Element>(_ elements: [Element], from source: IndexSet, to destination: Int) -> [Element] {
        let valid = source.filter { $0 < elements.count }
        let moved = valid.map { elements[$0] }
        var result = elements
        for index in valid.sorted(by: >) {
            result.remove(at: index)
        }
        let insertAt = min(max(destination - valid.filter { $0 < destination }.count, 0), result.count)
        result.insert(contentsOf: moved, at: insertAt)
        return result
    }
}

@MainActor
enum ShoppingStore {
    @discardableResult
    static func createList(named rawName: String, after existing: [ShopList], in context: ModelContext) -> ShopList {
        let cleaned = ItemText.clean(rawName)
        let name = cleaned.isEmpty ? String(localized: "Shopping List") : cleaned
        let order = (existing.map(\.sortOrder).max() ?? -1) + 1
        let list = ShopList(name: name, sortOrder: order)
        context.insert(list)
        save(context)
        return list
    }

    static func rename(_ list: ShopList, to rawName: String, in context: ModelContext) {
        let name = ItemText.clean(rawName)
        guard !name.isEmpty else { return }
        list.name = name
        save(context)
    }

    static func deleteList(_ list: ShopList, in context: ModelContext) {
        context.delete(list)
        save(context)
    }

    static func moveLists(_ lists: [ShopList], from source: IndexSet, to destination: Int, in context: ModelContext) {
        for (index, list) in Reorder.moving(lists, from: source, to: destination).enumerated() {
            list.sortOrder = index
        }
        save(context)
    }

    /// Adds a product. If it is already in the list, updates it instead; if it is in the cart, moves it back.
    @discardableResult
    static func addItem(named rawName: String, quantity rawQuantity: String, to list: ShopList, in context: ModelContext, now: Date = .now) -> ShopItem? {
        let name = ItemText.clean(rawName)
        guard !name.isEmpty else { return nil }
        let quantity = ItemText.clean(rawQuantity)
        let key = ItemText.key(name)
        let item: ShopItem
        if let existing = list.items.first(where: { ItemText.key($0.name) == key }) {
            item = existing
            if existing.isBought {
                existing.isBought = false
                existing.boughtAt = nil
                existing.addedAt = now
            }
            if !quantity.isEmpty {
                existing.quantity = quantity
            }
        } else {
            item = ShopItem(name: name, quantity: quantity, addedAt: now)
            context.insert(item)
            list.items.append(item)
        }
        recordUse(of: name, in: context, now: now)
        save(context)
        return item
    }

    static func update(_ item: ShopItem, name rawName: String, quantity rawQuantity: String, in context: ModelContext) {
        let name = ItemText.clean(rawName)
        guard !name.isEmpty else { return }
        item.name = name
        item.quantity = ItemText.clean(rawQuantity)
        save(context)
    }

    static func toggle(_ item: ShopItem, in context: ModelContext, now: Date = .now) {
        item.isBought.toggle()
        item.boughtAt = item.isBought ? now : nil
        save(context)
    }

    static func delete(_ item: ShopItem, in context: ModelContext) {
        item.list?.items.removeAll { $0 === item }
        context.delete(item)
        save(context)
    }

    static func uncheckAll(in list: ShopList, context: ModelContext) {
        for item in list.items where item.isBought {
            item.isBought = false
            item.boughtAt = nil
        }
        save(context)
    }

    static func deleteBought(in list: ShopList, context: ModelContext) {
        let bought = list.items.filter(\.isBought)
        list.items.removeAll { $0.isBought }
        for item in bought {
            context.delete(item)
        }
        save(context)
    }

    static func forgetSuggestion(named name: String, in context: ModelContext) {
        let key = ItemText.key(name)
        let descriptor = FetchDescriptor<FrequentItem>(predicate: #Predicate<FrequentItem> { $0.key == key })
        for entry in (try? context.fetch(descriptor)) ?? [] {
            context.delete(entry)
        }
        save(context)
    }

    static func recordUse(of name: String, in context: ModelContext, now: Date) {
        let key = ItemText.key(name)
        let descriptor = FetchDescriptor<FrequentItem>(predicate: #Predicate<FrequentItem> { $0.key == key })
        if let entry = try? context.fetch(descriptor).first {
            entry.timesAdded += 1
            entry.lastAdded = now
        } else {
            context.insert(FrequentItem(key: key, name: name, timesAdded: 1, lastAdded: now))
        }
    }

    private static func save(_ context: ModelContext) {
        try? context.save()
    }
}
