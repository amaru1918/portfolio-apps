import Foundation

// Pure logic without SwiftUI or SwiftData: months, totals, budget, CSV.

extension Decimal {
    var doubleValue: Double { NSDecimalNumber(decimal: self).doubleValue }

    /// Rounds to `scale` fraction digits.
    func rounded(scale: Int, mode: NSDecimalNumber.RoundingMode = .plain) -> Decimal {
        var input = self
        var result = Decimal()
        NSDecimalRound(&result, &input, scale, mode)
        return result
    }
}

// MARK: - Months

enum MonthMath {
    static func start(of date: Date, calendar: Calendar) -> Date {
        calendar.dateInterval(of: .month, for: date)?.start ?? calendar.startOfDay(for: date)
    }

    /// The month as a half-open range: from the 1st at 00:00 up to the 1st of the next month.
    static func range(of month: Date, calendar: Calendar) -> Range<Date> {
        let first = start(of: month, calendar: calendar)
        let next = calendar.date(byAdding: .month, value: 1, to: first) ?? first.addingTimeInterval(31 * 86_400)
        return first..<next
    }

    static func adding(_ months: Int, to month: Date, calendar: Calendar) -> Date {
        let first = start(of: month, calendar: calendar)
        return calendar.date(byAdding: .month, value: months, to: first) ?? first
    }

    /// `count` months that end with `month`, oldest first.
    static func months(_ count: Int, endingAt month: Date, calendar: Calendar) -> [Date] {
        guard count > 0 else { return [] }
        return (0..<count).reversed().map { adding(-$0, to: month, calendar: calendar) }
    }

    /// Days left in the month, today included. A past month has 0, a future month has all its days.
    static func daysLeft(in month: Date, now: Date, calendar: Calendar) -> Int {
        let bounds = range(of: month, calendar: calendar)
        guard now < bounds.upperBound else { return 0 }
        let from = now < bounds.lowerBound ? bounds.lowerBound : calendar.startOfDay(for: now)
        return max(calendar.dateComponents([.day], from: from, to: bounds.upperBound).day ?? 0, 0)
    }

    /// Date for a new expense while the user looks at `month`:
    /// now in the current month, the last day of a past month, the 1st of a future month.
    static func defaultDate(for month: Date, now: Date, calendar: Calendar) -> Date {
        let bounds = range(of: month, calendar: calendar)
        if bounds.contains(now) { return now }
        let day: Date
        if now < bounds.lowerBound {
            day = bounds.lowerBound
        } else {
            day = calendar.date(byAdding: .day, value: -1, to: bounds.upperBound) ?? bounds.lowerBound
        }
        return calendar.date(bySettingHour: 12, minute: 0, second: 0, of: day) ?? day
    }
}

// MARK: - Totals

struct CurrencyAmount: Equatable, Sendable {
    var code: String
    var amount: Decimal
}

enum Totals {
    /// One sum per currency. The main currency goes first, then bigger sums.
    static func byCurrency(_ items: [CurrencyAmount], main: String) -> [CurrencyAmount] {
        var sums: [String: Decimal] = [:]
        for item in items {
            sums[item.code.uppercased(), default: 0] += item.amount
        }
        let mainCode = main.uppercased()
        return sums
            .map { CurrencyAmount(code: $0.key, amount: $0.value) }
            .sorted { a, b in
                if (a.code == mainCode) != (b.code == mainCode) { return a.code == mainCode }
                if a.amount != b.amount { return a.amount > b.amount }
                return a.code < b.code
            }
    }

    static func sum(_ items: [CurrencyAmount], in code: String) -> Decimal {
        let code = code.uppercased()
        return items.reduce(Decimal(0)) { $1.code.uppercased() == code ? $0 + $1.amount : $0 }
    }
}

// MARK: - Breakdown by category

struct Share<Key: Hashable>: Equatable {
    var key: Key
    var amount: Decimal
    var fraction: Double
}

enum Breakdown {
    /// Sums the amounts per key, biggest first. Equal sums keep the order in which keys first appear.
    static func shares<Key: Hashable>(_ items: [(key: Key, amount: Decimal)]) -> [Share<Key>] {
        var order: [Key] = []
        var sums: [Key: Decimal] = [:]
        for item in items {
            if sums[item.key] == nil { order.append(item.key) }
            sums[item.key, default: 0] += item.amount
        }
        let total = sums.values.reduce(Decimal(0), +)
        guard total > 0 else { return [] }
        let totalValue = total.doubleValue
        var entries: [(index: Int, key: Key, amount: Decimal)] = []
        for (index, key) in order.enumerated() {
            let amount: Decimal = sums[key] ?? 0
            if amount > 0 {
                entries.append((index: index, key: key, amount: amount))
            }
        }
        entries.sort { a, b in
            if a.amount != b.amount { return a.amount > b.amount }
            return a.index < b.index
        }
        return entries.map { entry in
            Share(key: entry.key, amount: entry.amount, fraction: entry.amount.doubleValue / totalValue)
        }
    }

    /// Whole percents that add up to exactly 100 (largest remainder method).
    static func percents(_ fractions: [Double]) -> [Int] {
        let total = fractions.reduce(0, +)
        guard total > 0 else { return fractions.map { _ in 0 } }
        let raw = fractions.map { $0 / total * 100 }
        var result = raw.map { Int($0.rounded(.down)) }
        var left = 100 - result.reduce(0, +)
        let order = raw.indices.sorted { a, b in
            let ra = raw[a] - Double(result[a])
            let rb = raw[b] - Double(result[b])
            return ra != rb ? ra > rb : a < b
        }
        for index in order where left > 0 {
            result[index] += 1
            left -= 1
        }
        return result
    }
}

// MARK: - Budget

struct BudgetStatus: Equatable {
    enum Phase: Equatable {
        case past, current, future
    }

    let budget: Decimal
    let spent: Decimal
    let phase: Phase
    let daysLeft: Int

    /// `nil` when no budget is set.
    init?(budget: Decimal, spent: Decimal, month: Date, now: Date, calendar: Calendar) {
        guard budget > 0 else { return nil }
        self.budget = budget
        self.spent = spent
        let bounds = MonthMath.range(of: month, calendar: calendar)
        if now < bounds.lowerBound {
            phase = .future
        } else if now >= bounds.upperBound {
            phase = .past
        } else {
            phase = .current
        }
        daysLeft = MonthMath.daysLeft(in: month, now: now, calendar: calendar)
    }

    var remaining: Decimal { budget - spent }
    var isOver: Bool { spent > budget }
    var overBy: Decimal { max(spent - budget, 0) }
    var fraction: Double { spent.doubleValue / budget.doubleValue }
    var percentUsed: Int { Int((fraction * 100).rounded()) }

    /// What can still be spent per day, today included. Only for the current month; rounded down.
    var perDay: Decimal? {
        guard phase == .current, remaining > 0, daysLeft > 0 else { return nil }
        return (remaining / Decimal(daysLeft)).rounded(scale: 2, mode: .down)
    }
}

// MARK: - Days

struct DayGroup<Item> {
    let day: Date
    let items: [Item]
}

enum Days {
    /// Groups items by day, newest day first; inside a day the newest item goes first.
    static func groups<Item>(_ items: [Item], date: (Item) -> Date, calendar: Calendar) -> [DayGroup<Item>] {
        let sorted = items.enumerated()
            .sorted { a, b in
                let da = date(a.element)
                let db = date(b.element)
                return da != db ? da > db : a.offset < b.offset
            }
            .map(\.element)
        var days: [Date] = []
        var buckets: [Date: [Item]] = [:]
        for item in sorted {
            let day = calendar.startOfDay(for: date(item))
            if buckets[day] == nil { days.append(day) }
            buckets[day, default: []].append(item)
        }
        return days.map { DayGroup(day: $0, items: buckets[$0] ?? []) }
    }
}

// MARK: - Amount input

enum AmountInput {
    static let maximum: Decimal = 999_999_999

    /// Reads what the user typed: "12", "12,5", "1 234.56", "1.234,56". Up to 2 decimals, no minus.
    static func parse(_ text: String) -> Decimal? {
        let chars = Array(text.filter { !$0.isWhitespace && $0 != "'" })
        guard !chars.isEmpty,
              chars.allSatisfy({ ("0"..."9").contains($0) || $0 == "." || $0 == "," }) else { return nil }

        let separators = chars.indices.filter { chars[$0] == "." || chars[$0] == "," }
        var whole = chars[...]
        var fraction: ArraySlice<Character> = []
        if let last = separators.last {
            let mark = chars[last]
            let earlier = separators.dropLast()
            if earlier.contains(where: { chars[$0] == mark }) {
                // The same mark repeats, so it groups thousands and there is no fraction.
                guard separators.allSatisfy({ chars[$0] == mark }) else { return nil }
            } else {
                whole = chars[..<last]
                fraction = chars[(last + 1)...]
                guard fraction.count <= 2 else { return nil }
            }
        }

        // Thousands groups: 1–3 digits first, then exactly 3 digits each.
        let groups = whole.split(omittingEmptySubsequences: false) { $0 == "." || $0 == "," }
        if groups.count > 1 {
            guard let first = groups.first, (1...3).contains(first.count),
                  groups.dropFirst().allSatisfy({ $0.count == 3 }) else { return nil }
        }
        let digits = String(groups.joined())
        guard !digits.isEmpty || !fraction.isEmpty else { return nil }

        let literal = (digits.isEmpty ? "0" : digits) + (fraction.isEmpty ? "" : "." + String(fraction))
        guard let value = Decimal(string: literal, locale: Locale(identifier: "en_US_POSIX")),
              value <= maximum else { return nil }
        return value
    }

    /// The amount as it goes back into a text field: "29" or "38.40" (local decimal mark, no grouping).
    static func text(for amount: Decimal, locale: Locale = .current) -> String {
        let isWhole = amount == amount.rounded(scale: 0)
        return amount.formatted(
            .number.precision(.fractionLength(isWhole ? 0 : 2)).grouping(.never).locale(locale)
        )
    }
}

// MARK: - CSV

enum CSV {
    struct Row: Equatable {
        var date: Date
        var category: String
        var amount: Decimal
        var currency: String
        var note: String
    }

    /// Spreadsheets in countries with a decimal comma expect ";" between columns.
    static func delimiter(for locale: Locale) -> String {
        locale.decimalSeparator == "," ? ";" : ","
    }

    /// One header line and one line per row, oldest first. Lines end with CRLF (RFC 4180).
    static func make(rows: [Row], header: [String], locale: Locale, calendar: Calendar) -> String {
        let separator = delimiter(for: locale)
        var lines = [header.map { field($0, separator: separator) }.joined(separator: separator)]
        let sorted = rows.enumerated()
            .sorted { a, b in
                if a.element.date != b.element.date { return a.element.date < b.element.date }
                return a.offset < b.offset
            }
            .map(\.element)
        for row in sorted {
            let parts = calendar.dateComponents([.year, .month, .day], from: row.date)
            let day = String(format: "%04ld-%02ld-%02ld", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
            let amount = row.amount.formatted(
                .number.precision(.fractionLength(2)).grouping(.never).locale(locale)
            )
            lines.append([
                day,
                field(row.category, separator: separator),
                amount,
                field(row.currency, separator: separator),
                field(row.note, separator: separator),
            ].joined(separator: separator))
        }
        return lines.joined(separator: "\r\n") + "\r\n"
    }

    /// Quotes a text field when needed. A leading = + - @ gets an apostrophe so spreadsheets
    /// don't run it as a formula.
    static func field(_ text: String, separator: String) -> String {
        var value = text
        if let first = value.first, "=+-@\t\r".contains(first) {
            value = "'" + value
        }
        if value.contains(separator) || value.contains("\"") || value.contains("\n") || value.contains("\r") {
            value = "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return value
    }

    static func fileName(for month: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.year, .month], from: month)
        return String(format: "Expenses-%04ld-%02ld.csv", parts.year ?? 0, parts.month ?? 0)
    }
}
