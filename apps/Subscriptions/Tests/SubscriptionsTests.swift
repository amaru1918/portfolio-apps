import XCTest
@testable import Subscriptions

final class SubscriptionsTests: XCTestCase {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Prague") ?? .gmt
        return calendar
    }()

    private func date(_ month: Int, _ day: Int, _ hour: Int = 0, year: Int = 2026) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour)) ?? .distantPast
    }

    private func dec(_ text: String) -> Decimal {
        Decimal(string: text, locale: Locale(identifier: "en_US_POSIX")) ?? .nan
    }

    private func rounded(_ value: Decimal, _ scale: Int = 2) -> Decimal {
        var input = value
        var result = Decimal()
        NSDecimalRound(&result, &input, scale, .plain)
        return result
    }

    // MARK: - Cost and totals

    func testEveryPeriodConvertsToMonthAndYear() {
        XCTAssertEqual(Cost.yearly(dec("9.99"), .month), dec("119.88"))
        XCTAssertEqual(Cost.monthly(dec("13.99"), .month), dec("13.99"))
        XCTAssertEqual(Cost.yearly(10, .week), 520)
        XCTAssertEqual(rounded(Cost.monthly(10, .week)), dec("43.33"))
        XCTAssertEqual(Cost.monthly(120, .year), 10)
        XCTAssertEqual(Cost.yearly(120, .year), 120)
    }

    func testTotalsKeepCurrenciesApartWithTheMainOneFirst() {
        let totals = Totals.byCurrency([
            CostItem(price: 5, currencyCode: "USD", period: .week),
            CostItem(price: dec("9.99"), currencyCode: "EUR", period: .month),
            CostItem(price: 120, currencyCode: "eur", period: .year),
        ])
        XCTAssertEqual(totals.map(\.currencyCode), ["EUR", "USD"])
        XCTAssertEqual(totals[0].count, 2)
        XCTAssertEqual(totals[0].yearly, dec("239.88"))
        XCTAssertEqual(totals[0].monthly, dec("19.99"))
        XCTAssertEqual(totals[1].yearly, 260)
        XCTAssertEqual(rounded(totals[1].monthly), dec("21.67"))
        XCTAssertTrue(Totals.byCurrency([]).isEmpty)
    }

    // MARK: - Payment dates

    func testMonthlyPaymentsKeepTheEndOfTheMonth() {
        let anchor = date(1, 31, 9)
        XCTAssertEqual(Billing.nextCharge(anchor: anchor, period: .month, onOrAfter: date(2, 10), calendar: calendar), date(2, 28, 9))
        XCTAssertEqual(Billing.nextCharge(anchor: anchor, period: .month, onOrAfter: date(3, 1), calendar: calendar), date(3, 31, 9))
        XCTAssertEqual(
            Billing.charges(anchor: anchor, period: .month, onOrAfter: date(1, 31, 20), count: 3, calendar: calendar),
            [date(1, 31, 9), date(2, 28, 9), date(3, 31, 9)]
        )
    }

    func testOldDatesRollForwardAndTodayCounts() {
        let now = date(3, 10, 15)
        XCTAssertEqual(Billing.nextCharge(anchor: date(2, 1, 12), period: .week, onOrAfter: now, calendar: calendar), date(3, 15, 12))
        XCTAssertEqual(Billing.nextCharge(anchor: date(3, 10, 8), period: .month, onOrAfter: now, calendar: calendar), date(3, 10, 8))
        XCTAssertEqual(Billing.nextCharge(anchor: date(5, 2), period: .year, onOrAfter: now, calendar: calendar), date(5, 2))
        XCTAssertEqual(
            Billing.nextCharge(anchor: date(3, 9, year: 2025), period: .year, onOrAfter: now, calendar: calendar),
            date(3, 9, year: 2027)
        )
    }

    func testDaysUntilAndListGroups() {
        let now = date(3, 10, 23)
        XCTAssertEqual(Billing.daysUntil(date(3, 10, 1), from: now, calendar: calendar), 0)
        XCTAssertEqual(Billing.daysUntil(date(3, 11), from: now, calendar: calendar), 1)
        XCTAssertEqual(Billing.daysUntil(date(4, 9), from: now, calendar: calendar), 30)
        XCTAssertEqual([0, 7, 8, 30, 31].map(UpcomingGroup.group(daysUntil:)), [.nextWeek, .nextWeek, .nextMonth, .nextMonth, .later])
    }

    // MARK: - Reminders

    private func source(
        _ key: String,
        anchor: Date,
        period: BillingPeriod = .month,
        trialEnd: Date? = nil,
        daysBefore: Int
    ) -> ReminderSource {
        ReminderSource(key: key, name: key, price: 10, currencyCode: "EUR", period: period,
                       anchor: anchor, trialEnd: trialEnd, daysBefore: daysBefore)
    }

    func testRemindersComeAtTenAndSkipTimesAlreadyPassed() {
        let now = date(3, 10, 12)
        let items = ReminderPlan.items(for: [source("music", anchor: date(3, 12), daysBefore: 2)], now: now, calendar: calendar)
        // The payment on 12 March needed a reminder at 10:00 today, which has passed.
        XCTAssertEqual(items.map(\.fireDate), [date(4, 10, 10), date(5, 10, 10)])
        XCTAssertEqual(items.map(\.kind), [.payment, .payment])
        XCTAssertEqual(Set(items.map(\.identifier)).count, items.count)
    }

    func testTrialReminderCoversThePaymentOnTheSameDay() {
        let items = ReminderPlan.items(
            for: [source("course", anchor: date(3, 8), trialEnd: date(3, 8), daysBefore: 1)],
            now: date(3, 1, 9),
            calendar: calendar
        )
        XCTAssertEqual(items.map(\.kind), [.trialEnd, .payment, .payment, .payment])
        XCTAssertEqual(items.map(\.eventDate), [date(3, 8), date(4, 8), date(5, 8), date(6, 8)])
        XCTAssertEqual(items.first?.fireDate, date(3, 7, 10))
    }

    func testRemindersOffAreSkippedAndTheListIsCappedInOrder() {
        let now = date(3, 1, 9)
        XCTAssertTrue(ReminderPlan.items(for: [source("off", anchor: date(3, 20), daysBefore: 0)], now: now, calendar: calendar).isEmpty)
        XCTAssertTrue(ReminderPlan.items(for: [source("odd", anchor: date(3, 20), daysBefore: 5)], now: now, calendar: calendar).isEmpty)

        let many = (0..<30).map { source("s\($0)", anchor: date(3, 5 + $0 % 20), period: .week, daysBefore: 1) }
        let items = ReminderPlan.items(for: many, now: now, calendar: calendar)
        XCTAssertEqual(items.count, ReminderPlan.limit)
        XCTAssertEqual(items, items.sorted { ($0.fireDate, $0.identifier) < ($1.fireDate, $1.identifier) })
    }

    // MARK: - Price input

    func testPriceInputAcceptsCommaDotAndSpaces() {
        XCTAssertEqual(PriceInput.parse("9,99"), dec("9.99"))
        XCTAssertEqual(PriceInput.parse(" 9.99 "), dec("9.99"))
        XCTAssertEqual(PriceInput.parse("1 299,50"), dec("1299.5"))
        XCTAssertEqual(PriceInput.parse("1,299.50"), dec("1299.5"))
        XCTAssertEqual(PriceInput.parse("1\u{00A0}000"), 1000)
        XCTAssertEqual(PriceInput.parse("12"), 12)
        XCTAssertNil(PriceInput.parse(""))
        XCTAssertNil(PriceInput.parse("."))
        XCTAssertNil(PriceInput.parse("abc"))
        XCTAssertNil(PriceInput.parse("-5"))
        XCTAssertEqual(PriceInput.text(for: dec("9.9"), locale: Locale(identifier: "cs_CZ")), "9,9")
    }
}
