import SwiftUI
import SwiftData

/// Launch argument `-demoScreen N` opens screen N with demo data in an in-memory store.
enum DemoScreen: Int {
    case month = 1, category, editor, monthDark, settings

    static let current: DemoScreen? = {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-demoScreen"),
              index + 1 < arguments.count,
              let value = Int(arguments[index + 1]) else { return nil }
        return DemoScreen(rawValue: value)
    }()

    static var isActive: Bool { current != nil }

    var colorScheme: ColorScheme { self == .monthDark ? .dark : .light }
}

@MainActor
enum DemoData {
    static let editorNote = "Dinner with friends"

    private struct Entry {
        let key: String
        let amount: String
        let note: String
        let hour: Int
        let minute: Int
        var currency = "EUR"
        var fixed = false
    }

    private static let groceries: [(String, String)] = [
        ("42.80", "Supermarket"), ("18.35", "Bakery"), ("67.10", "Weekly shop"),
        ("23.90", "Farmers market"), ("54.25", "Supermarket"), ("31.60", "Corner shop"),
    ]

    private static let meals: [(String, String)] = [
        ("12.50", "Lunch"), ("38.40", editorNote), ("9.80", "Coffee and cake"), ("24.00", "Pizza"),
    ]

    private static let fixedEntries: [Int: Entry] = [
        1: Entry(key: "transport", amount: "29.00", note: "Monthly pass", hour: 7, minute: 50, fixed: true),
        3: Entry(key: "pets", amount: "21.50", note: "Cat food", hour: 17, minute: 30),
        4: Entry(key: "home", amount: "79.90", note: "Bookshelf", hour: 15, minute: 20),
        5: Entry(key: "bills", amount: "64.00", note: "Electricity", hour: 9, minute: 0, fixed: true),
        6: Entry(key: "health", amount: "11.60", note: "Pharmacy", hour: 12, minute: 15),
        7: Entry(key: "shopping", amount: "89.00", note: "Winter jacket", hour: 16, minute: 40),
        8: Entry(key: "bills", amount: "15.00", note: "Phone plan", hour: 9, minute: 0, fixed: true),
        9: Entry(key: "fun", amount: "18.00", note: "Cinema", hour: 20, minute: 30),
        10: Entry(key: "bills", amount: "25.00", note: "Internet", hour: 9, minute: 0, fixed: true),
        11: Entry(key: "fun", amount: "19.99", note: "Video game", hour: 21, minute: 10, currency: "USD"),
        12: Entry(key: "transport", amount: "14.20", note: "Taxi", hour: 8, minute: 20),
        13: Entry(key: "other", amount: "6.40", note: "Post office", hour: 10, minute: 30),
        14: Entry(key: "home", amount: "12.40", note: "Cleaning supplies", hour: 11, minute: 0),
        16: Entry(key: "health", amount: "35.00", note: "Dentist", hour: 10, minute: 0),
        18: Entry(key: "shopping", amount: "27.50", note: "Books", hour: 17, minute: 0),
        20: Entry(key: "fun", amount: "45.00", note: "Concert", hour: 19, minute: 30),
        22: Entry(key: "pets", amount: "38.00", note: "Vet", hour: 11, minute: 30),
        24: Entry(key: "travel", amount: "120.00", note: "Train tickets", hour: 10, minute: 45),
        26: Entry(key: "eatingOut", amount: "56.00", note: "Birthday dinner", hour: 20, minute: 0),
        28: Entry(key: "home", amount: "22.90", note: "Plants", hour: 14, minute: 0),
        30: Entry(key: "fun", amount: "12.00", note: "Museum", hour: 15, minute: 0),
    ]

    /// Six months of everyday spending in EUR (one game bought in USD), budget 1,500.
    static func fill(_ context: ModelContext, now: Date = .now, calendar: Calendar = .current) {
        let defaults = UserDefaults.standard
        defaults.set("EUR", forKey: Prefs.currencyKey)
        defaults.set("1500", forKey: Prefs.budgetKey)

        let byKey = CategorySeed.insertDefaults(context)
        let pets = ExpenseCategory(
            name: "Pets",
            symbol: "pawprint.fill",
            colorIndex: 10,
            sortOrder: DefaultCategory.allCases.count
        )
        context.insert(pets)

        let thisMonth = MonthMath.start(of: now, calendar: calendar)
        let today = calendar.startOfDay(for: now)
        let scales = [1.0, 0.94, 1.07, 0.97, 1.12, 0.9]

        for back in scales.indices {
            let month = MonthMath.adding(-back, to: thisMonth, calendar: calendar)
            let length = calendar.range(of: .day, in: .month, for: month)?.count ?? 30
            for day in 1...length {
                guard let dayStart = calendar.date(byAdding: .day, value: day - 1, to: month),
                      dayStart <= today else { continue }
                for entry in entries(day: day) {
                    var date = calendar.date(bySettingHour: entry.hour, minute: entry.minute, second: 0, of: dayStart) ?? dayStart
                    if date > now { date = now }
                    let base = Decimal(string: entry.amount, locale: Locale(identifier: "en_US_POSIX")) ?? 0
                    let amount = back == 0 || entry.fixed ? base : scaled(base, by: scales[back])
                    let expense = Expense(amount: amount, currencyCode: entry.currency, date: date, note: entry.note, createdAt: date)
                    context.insert(expense)
                    expense.category = entry.key == "pets" ? pets : DefaultCategory(rawValue: entry.key).flatMap { byKey[$0] }
                }
            }
        }
        try? context.save()
    }

    private static func entries(day: Int) -> [Entry] {
        var list: [Entry] = []
        if day % 2 == 1 {
            let item = groceries[(day / 2) % groceries.count]
            list.append(Entry(key: "groceries", amount: item.0, note: item.1, hour: 18, minute: 10))
        }
        if day % 3 == 0 {
            let item = meals[(day / 3) % meals.count]
            list.append(Entry(key: "eatingOut", amount: item.0, note: item.1, hour: 13, minute: 5))
        }
        if day % 4 == 2 {
            list.append(Entry(key: "eatingOut", amount: "3.80", note: "Coffee", hour: 8, minute: 40))
        }
        if let fixed = fixedEntries[day] {
            list.append(fixed)
        }
        return list
    }

    private static func scaled(_ value: Decimal, by factor: Double) -> Decimal {
        let cents = (value.doubleValue * factor * 100).rounded()
        return Decimal(cents) / 100
    }
}
