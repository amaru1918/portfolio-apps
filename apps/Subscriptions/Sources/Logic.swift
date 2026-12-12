import Foundation

/// How often a subscription is paid.
enum BillingPeriod: String, CaseIterable, Codable, Sendable, Identifiable {
    case week
    case month
    case year

    var id: String { rawValue }

    /// Payments in one year: 52 weeks, 12 months, 1 year.
    var paymentsPerYear: Decimal {
        switch self {
        case .week: 52
        case .month: 12
        case .year: 1
        }
    }

    /// Moves a date forward by `count` whole periods.
    func advance(_ date: Date, by count: Int, calendar: Calendar) -> Date {
        let moved: Date?
        switch self {
        case .week: moved = calendar.date(byAdding: .day, value: 7 * count, to: date)
        case .month: moved = calendar.date(byAdding: .month, value: count, to: date)
        case .year: moved = calendar.date(byAdding: .year, value: count, to: date)
        }
        return moved ?? date
    }
}

/// Converts a price to what it costs per year and per month.
enum Cost {
    static func yearly(_ price: Decimal, _ period: BillingPeriod) -> Decimal {
        price * period.paymentsPerYear
    }

    static func monthly(_ price: Decimal, _ period: BillingPeriod) -> Decimal {
        yearly(price, period) / 12
    }
}

struct CostItem: Sendable, Equatable {
    var price: Decimal
    var currencyCode: String
    var period: BillingPeriod
}

struct CurrencyTotal: Sendable, Equatable, Identifiable {
    var currencyCode: String
    var count: Int
    var monthly: Decimal
    var yearly: Decimal

    var id: String { currencyCode }
}

enum Totals {
    /// One total per currency: exchange rates need the internet, so currencies are never mixed.
    /// The currency with the most subscriptions comes first.
    static func byCurrency(_ items: [CostItem]) -> [CurrencyTotal] {
        var totals: [String: CurrencyTotal] = [:]
        for item in items {
            let code = item.currencyCode.uppercased()
            var total = totals[code] ?? CurrencyTotal(currencyCode: code, count: 0, monthly: 0, yearly: 0)
            total.count += 1
            total.yearly += Cost.yearly(item.price, item.period)
            totals[code] = total
        }
        return totals.values
            .map { total in
                var total = total
                total.monthly = total.yearly / 12
                return total
            }
            .sorted { lhs, rhs in
                if lhs.count != rhs.count { return lhs.count > rhs.count }
                if lhs.yearly != rhs.yearly { return lhs.yearly > rhs.yearly }
                return lhs.currencyCode < rhs.currencyCode
            }
    }
}

enum Billing {
    /// Number of periods from `anchor` to the first payment on or after `day`.
    /// Counting from the anchor keeps month ends: 31 Jan → 28 Feb → 31 Mar.
    static func firstIndex(anchor: Date, period: BillingPeriod, onOrAfter day: Date, calendar: Calendar) -> Int {
        let start = calendar.startOfDay(for: day)
        var index = 0
        while index < 100_000,
              calendar.startOfDay(for: period.advance(anchor, by: index, calendar: calendar)) < start {
            index += 1
        }
        return index
    }

    /// The next `count` payments on or after `day`.
    static func charges(
        anchor: Date,
        period: BillingPeriod,
        onOrAfter day: Date,
        count: Int,
        calendar: Calendar = .current
    ) -> [Date] {
        guard count > 0 else { return [] }
        let first = firstIndex(anchor: anchor, period: period, onOrAfter: day, calendar: calendar)
        return (0..<count).map { period.advance(anchor, by: first + $0, calendar: calendar) }
    }

    static func nextCharge(anchor: Date, period: BillingPeriod, onOrAfter day: Date, calendar: Calendar = .current) -> Date {
        period.advance(anchor, by: firstIndex(anchor: anchor, period: period, onOrAfter: day, calendar: calendar), calendar: calendar)
    }

    /// Whole days from today to `date`: 0 is today, 1 is tomorrow.
    static func daysUntil(_ date: Date, from now: Date, calendar: Calendar = .current) -> Int {
        calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: date)).day ?? 0
    }
}

/// Groups of the home list.
enum UpcomingGroup: Int, CaseIterable, Sendable, Identifiable {
    case nextWeek
    case nextMonth
    case later

    var id: Int { rawValue }

    static func group(daysUntil days: Int) -> UpcomingGroup {
        if days <= 7 { return .nextWeek }
        if days <= 30 { return .nextMonth }
        return .later
    }
}

/// What a subscription needs for reminders, copied out of the database.
struct ReminderSource: Sendable, Equatable {
    var key: String
    var name: String
    var price: Decimal
    var currencyCode: String
    var period: BillingPeriod
    var anchor: Date
    /// Set only while the subscription is marked as a free trial.
    var trialEnd: Date?
    /// 0 means the reminder is off.
    var daysBefore: Int
}

struct ReminderItem: Sendable, Equatable {
    enum Kind: String, Sendable {
        case payment
        case trialEnd
    }

    var identifier: String
    var sourceIndex: Int
    var kind: Kind
    var eventDate: Date
    var fireDate: Date
}

enum ReminderPlan {
    static let daysRange = 1...3
    /// iOS keeps at most 64 pending notifications per app.
    static let limit = 60
    /// Payments scheduled ahead for each subscription; the list is renewed every time the app opens.
    static let paymentsAhead = 3
    static let hour = 10

    static func items(for sources: [ReminderSource], now: Date, calendar: Calendar = .current) -> [ReminderItem] {
        let today = calendar.startOfDay(for: now)
        var result: [ReminderItem] = []
        for (index, source) in sources.enumerated() where daysRange.contains(source.daysBefore) {
            let add = { (kind: ReminderItem.Kind, event: Date) in
                guard let fire = fireDate(for: event, daysBefore: source.daysBefore, calendar: calendar), fire > now else { return }
                let stamp = Int(calendar.startOfDay(for: event).timeIntervalSince1970)
                result.append(ReminderItem(
                    identifier: "\(source.key).\(kind.rawValue).\(stamp)",
                    sourceIndex: index,
                    kind: kind,
                    eventDate: event,
                    fireDate: fire
                ))
            }
            var paymentsFrom = today
            if let trialEnd = source.trialEnd, calendar.startOfDay(for: trialEnd) >= today {
                add(.trialEnd, trialEnd)
                // The payment on the day the trial ends is covered by the trial reminder.
                let endDay = calendar.startOfDay(for: trialEnd)
                paymentsFrom = calendar.date(byAdding: .day, value: 1, to: endDay) ?? endDay
            }
            let payments = Billing.charges(
                anchor: source.anchor,
                period: source.period,
                onOrAfter: paymentsFrom,
                count: paymentsAhead,
                calendar: calendar
            )
            for payment in payments {
                add(.payment, payment)
            }
        }
        let sorted = result.sorted { ($0.fireDate, $0.identifier) < ($1.fireDate, $1.identifier) }
        return Array(sorted.prefix(limit))
    }

    /// 10:00 on the day that is `daysBefore` days before the event.
    static func fireDate(for event: Date, daysBefore: Int, calendar: Calendar) -> Date? {
        guard let day = calendar.date(byAdding: .day, value: -daysBefore, to: calendar.startOfDay(for: event)) else { return nil }
        return calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day)
    }
}

/// Reads a typed price: "9,99", "9.99", "1 299,50" and "1,299.50" all work.
enum PriceInput {
    static func parse(_ text: String) -> Decimal? {
        var digits = text.filter { !$0.isWhitespace && $0 != "'" }
        digits = digits.replacingOccurrences(of: ",", with: ".")
        if let last = digits.lastIndex(of: ".") {
            let whole = digits[..<last].replacingOccurrences(of: ".", with: "")
            digits = whole + digits[last...]
        }
        guard digits.contains(where: \.isNumber),
              digits.allSatisfy({ $0.isASCII && ($0.isNumber || $0 == ".") }) else { return nil }
        return Decimal(string: digits, locale: Locale(identifier: "en_US_POSIX"))
    }

    /// The price as the user would type it in their language.
    static func text(for price: Decimal, locale: Locale = .current) -> String {
        price.formatted(.number.precision(.fractionLength(0...2)).grouping(.never).locale(locale))
    }
}
