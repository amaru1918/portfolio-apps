import SwiftData
import XCTest
@testable import ShoppingList

@MainActor
final class ShoppingListTests: XCTestCase {
    private func withStore(_ body: (ModelContext) throws -> Void) throws {
        let container = try ModelContainer(
            for: ShopList.self, ShopItem.self, FrequentItem.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        try withExtendedLifetime(container) {
            try body(container.mainContext)
        }
    }

    func testCleanAndKeyIgnoreSpacesAndCase() {
        XCTAssertEqual(ItemText.clean("  Oat \n  milk  "), "Oat milk")
        XCTAssertEqual(ItemText.key(" OAT  Milk"), ItemText.key("oat milk"))
        XCTAssertEqual(ItemText.clean("   "), "")
    }

    func testSuggestionsPreferNameStartThenFrequency() {
        let date = Date(timeIntervalSince1970: 1_000_000)
        let candidates = [
            SuggestionCandidate(name: "Coffee beans", timesAdded: 20, lastAdded: date),
            SuggestionCandidate(name: "Basil", timesAdded: 2, lastAdded: date),
            SuggestionCandidate(name: "Bananas", timesAdded: 5, lastAdded: date),
            SuggestionCandidate(name: "Butter", timesAdded: 9, lastAdded: date),
            SuggestionCandidate(name: "Milk", timesAdded: 30, lastAdded: date),
        ]
        XCTAssertEqual(
            Suggestions.make(query: " b", from: candidates, excluding: ["BUTTER"], limit: 10),
            ["Bananas", "Basil", "Coffee beans"]
        )
        XCTAssertEqual(
            Suggestions.make(query: "", from: candidates, excluding: [], limit: 2),
            ["Milk", "Coffee beans"]
        )
    }

    func testSuggestionsIgnoreDiacriticsAndDuplicates() {
        let date = Date(timeIntervalSince1970: 0)
        let candidates = [
            SuggestionCandidate(name: "Čaj", timesAdded: 3, lastAdded: date),
            SuggestionCandidate(name: "čaj", timesAdded: 1, lastAdded: date),
            SuggestionCandidate(name: "Яблоки", timesAdded: 4, lastAdded: date),
        ]
        XCTAssertEqual(Suggestions.make(query: "caj", from: candidates, excluding: [], limit: 5), ["Čaj"])
        XCTAssertEqual(Suggestions.make(query: "ябл", from: candidates, excluding: [], limit: 5), ["Яблоки"])
    }

    func testShareTextListsItemsAndCart() {
        let text = ShareText.make(
            title: "Groceries",
            toBuy: [ShareLine(name: "Milk", quantity: "2 l"), ShareLine(name: " Bread ", quantity: "")],
            inCart: [ShareLine(name: "Eggs", quantity: "10")],
            inCartHeading: "In cart:"
        )
        XCTAssertEqual(text, "Groceries\n• Milk — 2 l\n• Bread\n\nIn cart:\n✓ Eggs — 10")
        XCTAssertEqual(ShareText.make(title: "Empty", toBuy: [], inCart: [], inCartHeading: "In cart:"), "Empty")
    }

    func testReorderMatchesListMoveSemantics() {
        let letters = ["a", "b", "c", "d"]
        XCTAssertEqual(Reorder.moving(letters, from: [0], to: 3), ["b", "c", "a", "d"])
        XCTAssertEqual(Reorder.moving(letters, from: [3], to: 0), ["d", "a", "b", "c"])
        XCTAssertEqual(Reorder.moving(letters, from: [0, 2], to: 4), ["b", "d", "a", "c"])
    }

    func testAddingTogglingAndClearingItems() throws {
        try withStore { context in
            let list = ShoppingStore.createList(named: "  Groceries ", after: [], in: context)
            XCTAssertEqual(list.name, "Groceries")

            ShoppingStore.addItem(named: "Milk", quantity: " 2 l ", to: list, in: context)
            ShoppingStore.addItem(named: " milk", quantity: "", to: list, in: context)
            XCTAssertEqual(list.items.count, 1)
            XCTAssertEqual(list.items.first?.quantity, "2 l")
            XCTAssertNil(ShoppingStore.addItem(named: "   ", quantity: "1", to: list, in: context))

            let bread = try XCTUnwrap(ShoppingStore.addItem(named: "Bread", quantity: "", to: list, in: context))
            ShoppingStore.toggle(bread, in: context)
            XCTAssertEqual(list.itemsInCart.map(\.name), ["Bread"])
            XCTAssertEqual(list.itemsToBuy.map(\.name), ["Milk"])

            ShoppingStore.addItem(named: "BREAD", quantity: "2", to: list, in: context)
            XCTAssertTrue(list.itemsInCart.isEmpty)
            XCTAssertEqual(bread.quantity, "2")

            for item in list.items {
                ShoppingStore.toggle(item, in: context)
            }
            ShoppingStore.uncheckAll(in: list, context: context)
            XCTAssertEqual(list.itemsToBuy.count, 2)

            ShoppingStore.toggle(bread, in: context)
            ShoppingStore.deleteBought(in: list, context: context)
            XCTAssertEqual(list.items.map(\.name), ["Milk"])
            XCTAssertEqual(try context.fetchCount(FetchDescriptor<ShopItem>()), 1)

            let history = try context.fetch(FetchDescriptor<FrequentItem>(sortBy: [SortDescriptor(\.name)]))
            XCTAssertEqual(history.map(\.name), ["Bread", "Milk"])
            XCTAssertEqual(history.map(\.timesAdded), [2, 2])
        }
    }

    func testCreatingRenamingMovingAndDeletingLists() throws {
        try withStore { context in
            let first = ShoppingStore.createList(named: "Home", after: [], in: context)
            let second = ShoppingStore.createList(named: "Party", after: [first], in: context)
            let third = ShoppingStore.createList(named: "   ", after: [first, second], in: context)
            XCTAssertEqual([first, second, third].map(\.sortOrder), [0, 1, 2])
            XCTAssertEqual(third.name, String(localized: "Shopping List"))

            ShoppingStore.rename(second, to: "  ", in: context)
            XCTAssertEqual(second.name, "Party")
            ShoppingStore.rename(second, to: " Birthday  party ", in: context)
            XCTAssertEqual(second.name, "Birthday party")

            ShoppingStore.moveLists([first, second, third], from: [2], to: 0, in: context)
            let ordered = try context.fetch(FetchDescriptor<ShopList>(sortBy: [SortDescriptor(\.sortOrder)]))
            XCTAssertEqual(ordered.map(\.name), [third.name, "Home", "Birthday party"])

            ShoppingStore.addItem(named: "Cake", quantity: "", to: second, in: context)
            ShoppingStore.deleteList(second, in: context)
            XCTAssertEqual(try context.fetchCount(FetchDescriptor<ShopList>()), 2)
            XCTAssertEqual(try context.fetchCount(FetchDescriptor<ShopItem>()), 0)
        }
    }

    func testTranslationsAreBundled() throws {
        let expected = ["cs": "Odškrtnout vše", "uk": "Зняти всі позначки", "ru": "Снять все отметки"]
        for (language, text) in expected {
            let path = try XCTUnwrap(Bundle.main.path(forResource: language, ofType: "lproj"), "No \(language).lproj")
            let bundle = try XCTUnwrap(Bundle(path: path))
            XCTAssertEqual(bundle.localizedString(forKey: "Uncheck All", value: nil, table: nil), text)
        }
    }
}
