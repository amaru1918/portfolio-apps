import Foundation
import SwiftData

enum DefaultCategory: String, CaseIterable {
    case groceries, eatingOut, transport, home, bills, health, shopping, fun, travel, other

    var title: LocalizedStringResource {
        switch self {
        case .groceries: "Groceries"
        case .eatingOut: "Eating Out"
        case .transport: "Transport"
        case .home: "Home"
        case .bills: "Bills"
        case .health: "Health"
        case .shopping: "Shopping"
        case .fun: "Fun"
        case .travel: "Travel"
        case .other: "Other"
        }
    }

    var symbol: String {
        switch self {
        case .groceries: "cart.fill"
        case .eatingOut: "fork.knife"
        case .transport: "tram.fill"
        case .home: "house.fill"
        case .bills: "bolt.fill"
        case .health: "cross.case.fill"
        case .shopping: "bag.fill"
        case .fun: "gamecontroller.fill"
        case .travel: "airplane"
        case .other: "square.grid.2x2.fill"
        }
    }

    var colorIndex: Int {
        switch self {
        case .groceries: 0
        case .eatingOut: 1
        case .transport: 2
        case .home: 3
        case .bills: 4
        case .health: 5
        case .shopping: 6
        case .fun: 7
        case .travel: 8
        case .other: 9
        }
    }
}

@Model
final class ExpenseCategory {
    var uid: UUID = UUID()
    /// Empty for a built-in category that keeps its translated name.
    var name: String = ""
    var defaultKey: String?
    var symbol: String = "square.grid.2x2.fill"
    var colorIndex: Int = 0
    var sortOrder: Int = 0
    var createdAt: Date = Date()
    @Relationship(deleteRule: .nullify, inverse: \Expense.category)
    var expenses: [Expense] = []

    init(name: String, defaultKey: String? = nil, symbol: String, colorIndex: Int, sortOrder: Int, createdAt: Date = .now) {
        self.uid = UUID()
        self.name = name
        self.defaultKey = defaultKey
        self.symbol = symbol
        self.colorIndex = colorIndex
        self.sortOrder = sortOrder
        self.createdAt = createdAt
    }

    var builtIn: DefaultCategory? {
        defaultKey.flatMap(DefaultCategory.init(rawValue:))
    }

    var displayName: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { return trimmed }
        if let builtIn { return String(localized: builtIn.title) }
        return String(localized: "Untitled")
    }
}

@Model
final class Expense {
    var uid: UUID = UUID()
    var amount: Decimal = 0
    var currencyCode: String = "EUR"
    var date: Date = Date()
    var note: String = ""
    var createdAt: Date = Date()
    var category: ExpenseCategory?

    /// Set `category` after inserting the expense into a context.
    init(amount: Decimal, currencyCode: String, date: Date, note: String = "", createdAt: Date = .now) {
        self.uid = UUID()
        self.amount = amount
        self.currencyCode = currencyCode
        self.date = date
        self.note = note
        self.createdAt = createdAt
    }

    var money: CurrencyAmount {
        CurrencyAmount(code: currencyCode, amount: amount)
    }
}

@MainActor
enum CategorySeed {
    static let flagKey = "categoriesSeeded.v1"

    /// Adds the standard categories on the first launch only, so deleted ones don't come back.
    static func seedIfNeeded(_ context: ModelContext) {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: flagKey) else { return }
        let count = (try? context.fetchCount(FetchDescriptor<ExpenseCategory>())) ?? 0
        if count == 0 {
            insertDefaults(context)
            try? context.save()
        }
        defaults.set(true, forKey: flagKey)
    }

    @discardableResult
    static func insertDefaults(_ context: ModelContext) -> [DefaultCategory: ExpenseCategory] {
        var result: [DefaultCategory: ExpenseCategory] = [:]
        for (index, item) in DefaultCategory.allCases.enumerated() {
            let category = ExpenseCategory(
                name: "",
                defaultKey: item.rawValue,
                symbol: item.symbol,
                colorIndex: item.colorIndex,
                sortOrder: index
            )
            context.insert(category)
            result[item] = category
        }
        return result
    }
}

enum Prefs {
    static let currencyKey = "defaultCurrency"
    static let budgetKey = "monthlyBudget"

    static var deviceCurrency: String {
        Locale.current.currency?.identifier ?? "USD"
    }

    static func currency(from stored: String) -> String {
        stored.isEmpty ? deviceCurrency : stored
    }
}
