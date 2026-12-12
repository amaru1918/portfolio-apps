import SwiftUI
import UIKit
import CoreTransferable
import UniformTypeIdentifiers

// MARK: - Colors

extension UIColor {
    convenience init(hex: String) {
        let value = UInt64(hex, radix: 16) ?? 0
        self.init(
            red: CGFloat((value >> 16) & 0xFF) / 255,
            green: CGFloat((value >> 8) & 0xFF) / 255,
            blue: CGFloat(value & 0xFF) / 255,
            alpha: 1
        )
    }
}

extension Color {
    init(hex: String) {
        self.init(uiColor: UIColor(hex: hex))
    }

    init(light: String, dark: String) {
        self.init(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light)
        })
    }

    /// Accent: lagoon blue with rounded type — the look of this app only.
    static let lagoon = Color(light: "0A7499", dark: "4CC3E8")
    static let page = Color(light: "EDF2F5", dark: "0A1014")
    static let panel = Color(light: "FFFFFF", dark: "151D23")
    static let quiet = Color(light: "56636D", dark: "97A5AF")
    static let heroTop = Color(light: "0B7AA3", dark: "145A75")
    static let heroBottom = Color(light: "07507A", dark: "0B2C3D")
    static let overBudget = Color(hex: "FFB3A6")
    static let danger = Color(light: "B42F25", dark: "FF7A6E")
    static let onAccent = Color(light: "FFFFFF", dark: "04202B")
}

enum Palette {
    static let hex = [
        "2E9E6A", "E07A2E", "2F7FD6", "8A5CD1", "B7860B", "D9467A",
        "1597A0", "D64545", "4C6A9C", "7A8591", "8C6A4F", "C25BB5",
    ]

    static func color(_ index: Int) -> Color {
        Color(hex: hex[((index % hex.count) + hex.count) % hex.count])
    }

    static func name(_ index: Int) -> LocalizedStringResource {
        switch ((index % hex.count) + hex.count) % hex.count {
        case 0: "Green"
        case 1: "Orange"
        case 2: "Blue"
        case 3: "Purple"
        case 4: "Mustard"
        case 5: "Pink"
        case 6: "Teal"
        case 7: "Red"
        case 8: "Slate"
        case 9: "Gray"
        case 10: "Brown"
        default: "Orchid"
        }
    }
}

enum SymbolCatalog {
    static let symbols = [
        "cart.fill", "fork.knife", "cup.and.saucer.fill", "tram.fill", "car.fill", "fuelpump.fill",
        "airplane", "house.fill", "bolt.fill", "wifi", "phone.fill", "cross.case.fill",
        "pills.fill", "bag.fill", "tshirt.fill", "gift.fill", "gamecontroller.fill", "film.fill",
        "book.fill", "graduationcap.fill", "pawprint.fill", "dumbbell.fill", "wrench.and.screwdriver.fill", "square.grid.2x2.fill",
    ]

    static func name(_ symbol: String) -> LocalizedStringResource {
        switch symbol {
        case "cart.fill": "Cart"
        case "fork.knife": "Food"
        case "cup.and.saucer.fill": "Coffee"
        case "tram.fill": "Tram"
        case "car.fill": "Car"
        case "fuelpump.fill": "Fuel"
        case "airplane": "Plane"
        case "house.fill": "House"
        case "bolt.fill": "Electricity"
        case "wifi": "Internet"
        case "phone.fill": "Phone"
        case "cross.case.fill": "First Aid"
        case "pills.fill": "Medicine"
        case "bag.fill": "Bag"
        case "tshirt.fill": "Clothes"
        case "gift.fill": "Gift"
        case "gamecontroller.fill": "Games"
        case "film.fill": "Film"
        case "book.fill": "Book"
        case "graduationcap.fill": "Education"
        case "pawprint.fill": "Pets"
        case "dumbbell.fill": "Sport"
        case "wrench.and.screwdriver.fill": "Repairs"
        default: "Other"
        }
    }
}

// MARK: - Category look

struct CategoryLook {
    let name: String
    let symbol: String
    let color: Color

    init(name: String, symbol: String, colorIndex: Int) {
        self.name = name
        self.symbol = symbol
        self.color = Palette.color(colorIndex)
    }

    /// `nil` means the expense has no category (its category was deleted).
    init(_ category: ExpenseCategory?) {
        if let category {
            self.init(name: category.displayName, symbol: category.symbol, colorIndex: category.colorIndex)
        } else {
            self.init(name: String(localized: "No Category"), symbol: "questionmark", colorIndex: 9)
        }
    }
}

struct CategoryIcon: View {
    let look: CategoryLook
    var size: CGFloat = 40

    var body: some View {
        Image(systemName: look.symbol)
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(look.color.gradient, in: Circle())
            .accessibilityHidden(true)
    }
}

struct ShareBar: View {
    let fraction: Double
    let color: Color

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.quiet.opacity(0.15))
                Capsule()
                    .fill(color)
                    .frame(width: max(geometry.size.width * min(max(fraction, 0), 1), 6))
            }
        }
        .frame(height: 6)
        .accessibilityHidden(true)
    }
}

// MARK: - Text

enum Money {
    static func text(_ amount: Decimal, _ code: String) -> String {
        amount.formatted(.currency(code: code))
    }

    static func short(_ amount: Decimal, _ code: String) -> String {
        amount.formatted(.currency(code: code).precision(.fractionLength(0)))
    }

    static func list(_ items: [CurrencyAmount]) -> String {
        items.map { text($0.amount, $0.code) }.joined(separator: " · ")
    }

    static func percent(_ value: Int) -> String {
        (Double(value) / 100).formatted(.percent.precision(.fractionLength(0)))
    }
}

enum DayText {
    static func title(for day: Date, now: Date = .now, calendar: Calendar = .current) -> String {
        if calendar.isDate(day, inSameDayAs: now) { return String(localized: "Today") }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
           calendar.isDate(day, inSameDayAs: yesterday) {
            return String(localized: "Yesterday")
        }
        return capitalized(day.formatted(.dateTime.weekday(.wide).day().month(.wide)))
    }

    static func month(_ month: Date) -> String {
        capitalized(month.formatted(.dateTime.month(.wide).year()))
    }

    private static func capitalized(_ text: String) -> String {
        text.prefix(1).uppercased() + text.dropFirst()
    }
}

enum CurrencyCatalog {
    static let featured = ["CZK", "EUR", "UAH", "USD"]
    static let others = [
        "GBP", "PLN", "CHF", "HUF", "RON", "BGN", "SEK", "NOK", "DKK", "ISK", "TRY", "GEL", "MDL", "KZT",
        "CAD", "AUD", "NZD", "JPY", "CNY", "KRW", "INR", "ILS", "AED", "BRL", "MXN", "ZAR", "SGD", "HKD", "THB",
    ]

    /// The phone's currency first, then `extra`, then CZK, EUR, UAH, USD and the rest.
    static func codes(including extra: String) -> [String] {
        var list: [String] = []
        for code in [Prefs.deviceCurrency, extra] + featured + others {
            let code = code.uppercased()
            if !code.isEmpty && !list.contains(code) { list.append(code) }
        }
        return list
    }

    static func name(_ code: String) -> String {
        let name = Locale.current.localizedString(forCurrencyCode: code) ?? code
        return name.prefix(1).uppercased() + name.dropFirst()
    }

    static func title(_ code: String) -> String {
        "\(name(code)) (\(code))"
    }
}

// MARK: - Export

struct CSVFile: Transferable {
    let fileName: String
    let text: String

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .commaSeparatedText) { file in
            let folder = FileManager.default.temporaryDirectory.appendingPathComponent("Export", isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let url = folder.appendingPathComponent(file.fileName)
            // The byte order mark helps Excel read accents and Cyrillic correctly.
            try Data(("\u{FEFF}" + file.text).utf8).write(to: url, options: .atomic)
            return SentTransferredFile(url)
        }
    }
}

@MainActor
enum Export {
    static func file(month: Date, expenses: [Expense], calendar: Calendar = .current) -> CSVFile {
        let bounds = MonthMath.range(of: month, calendar: calendar)
        let rows = expenses
            .filter { bounds.contains($0.date) }
            .map {
                CSV.Row(
                    date: $0.date,
                    category: CategoryLook($0.category).name,
                    amount: $0.amount,
                    currency: $0.currencyCode,
                    note: $0.note
                )
            }
        let header = [
            String(localized: "Date"),
            String(localized: "Category"),
            String(localized: "Amount"),
            String(localized: "Currency"),
            String(localized: "Note"),
        ]
        return CSVFile(
            fileName: CSV.fileName(for: month, calendar: calendar),
            text: CSV.make(rows: rows, header: header, locale: .current, calendar: calendar)
        )
    }
}
