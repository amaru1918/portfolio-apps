import XCTest
@testable import Expenses

final class ExpensesTests: XCTestCase {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Prague")!
        calendar.locale = Locale(identifier: "en_US_POSIX")
        return calendar
    }()

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    private func dec(_ text: String) -> Decimal {
        Decimal(string: text, locale: Locale(identifier: "en_US_POSIX"))!
    }

    // MARK: Months

    func testMonthRangeAndShifting() {
        // March 2026 has the switch to summer time on the 29th.
        let range = MonthMath.range(of: date(2026, 3, 15), calendar: calendar)
        XCTAssertEqual(range.lowerBound, date(2026, 3, 1, 0))
        XCTAssertEqual(range.upperBound, date(2026, 4, 1, 0))
        XCTAssertTrue(range.contains(date(2026, 3, 31, 23, 59)))
        XCTAssertFalse(range.contains(date(2026, 4, 1, 0)))

        XCTAssertEqual(MonthMath.adding(-3, to: date(2026, 1, 20), calendar: calendar), date(2025, 10, 1, 0))
        XCTAssertEqual(
            MonthMath.months(3, endingAt: date(2026, 2, 10), calendar: calendar),
            [date(2025, 12, 1, 0), date(2026, 1, 1, 0), date(2026, 2, 1, 0)]
        )
    }

    func testDaysLeftCountsToday() {
        let december = date(2026, 12, 1, 0)
        XCTAssertEqual(MonthMath.daysLeft(in: december, now: date(2026, 12, 13, 15), calendar: calendar), 19)
        XCTAssertEqual(MonthMath.daysLeft(in: december, now: date(2026, 12, 31, 23), calendar: calendar), 1)
        XCTAssertEqual(MonthMath.daysLeft(in: date(2026, 11, 1, 0), now: date(2026, 12, 13), calendar: calendar), 0)
        XCTAssertEqual(MonthMath.daysLeft(in: date(2027, 2, 1, 0), now: date(2026, 12, 13), calendar: calendar), 28)
    }

    func testDefaultDateFollowsTheShownMonth() {
        let now = date(2026, 12, 13, 9, 30)
        XCTAssertEqual(MonthMath.defaultDate(for: date(2026, 12, 1, 0), now: now, calendar: calendar), now)
        XCTAssertEqual(MonthMath.defaultDate(for: date(2026, 11, 1, 0), now: now, calendar: calendar), date(2026, 11, 30, 12))
        XCTAssertEqual(MonthMath.defaultDate(for: date(2027, 1, 1, 0), now: now, calendar: calendar), date(2027, 1, 1, 12))
    }

    // MARK: Totals and breakdown

    func testTotalsPutTheMainCurrencyFirst() {
        let items = [
            CurrencyAmount(code: "USD", amount: dec("5")),
            CurrencyAmount(code: "eur", amount: dec("10")),
            CurrencyAmount(code: "CZK", amount: dec("100")),
            CurrencyAmount(code: "EUR", amount: dec("2.5")),
        ]
        XCTAssertEqual(Totals.byCurrency(items, main: "eur"), [
            CurrencyAmount(code: "EUR", amount: dec("12.5")),
            CurrencyAmount(code: "CZK", amount: dec("100")),
            CurrencyAmount(code: "USD", amount: dec("5")),
        ])
        XCTAssertEqual(Totals.sum(items, in: "usd"), dec("5"))
        XCTAssertEqual(Totals.sum(items, in: "GBP"), 0)
    }

    func testBreakdownSortsBiggestFirstAndKeepsOrderOnTies() {
        let shares = Breakdown.shares([
            (key: "a", amount: dec("10")),
            (key: "b", amount: dec("30")),
            (key: "c", amount: dec("10")),
            (key: "a", amount: dec("5")),
            (key: "d", amount: dec("0")),
        ])
        XCTAssertEqual(shares.map(\.key), ["b", "a", "c"])
        XCTAssertEqual(shares.map(\.amount), [dec("30"), dec("15"), dec("10")])
        XCTAssertEqual(shares[0].fraction, 30.0 / 55.0, accuracy: 1e-9)

        let ties = Breakdown.shares([(key: "x", amount: dec("5")), (key: "y", amount: dec("5"))])
        XCTAssertEqual(ties.map(\.key), ["x", "y"])
        XCTAssertTrue(Breakdown.shares([(key: "z", amount: dec("0"))]).isEmpty)
    }

    func testPercentsAddUpToHundred() {
        XCTAssertEqual(Breakdown.percents([1.0 / 3, 1.0 / 3, 1.0 / 3]), [34, 33, 33])
        XCTAssertEqual(Breakdown.percents([0.5, 0.25, 0.25]), [50, 25, 25])
        XCTAssertEqual(Breakdown.percents([0.996, 0.004]), [100, 0])
        XCTAssertEqual(Breakdown.percents([0, 0]), [0, 0])
        XCTAssertEqual(Breakdown.percents([]), [])
    }

    // MARK: Budget

    func testBudgetInTheCurrentMonth() throws {
        let status = try XCTUnwrap(BudgetStatus(
            budget: dec("1500"), spent: dec("746.5"),
            month: date(2026, 12, 1, 0), now: date(2026, 12, 13, 10), calendar: calendar
        ))
        XCTAssertEqual(status.phase, .current)
        XCTAssertEqual(status.remaining, dec("753.5"))
        XCTAssertEqual(status.daysLeft, 19)
        XCTAssertEqual(status.perDay, dec("39.65"))   // 753.5 / 19 = 39.657…, rounded down
        XCTAssertFalse(status.isOver)
        XCTAssertEqual(status.percentUsed, 50)
    }

    func testBudgetOverPastAndFuture() throws {
        let over = try XCTUnwrap(BudgetStatus(
            budget: dec("100"), spent: dec("120"),
            month: date(2026, 11, 1, 0), now: date(2026, 12, 13), calendar: calendar
        ))
        XCTAssertEqual(over.phase, .past)
        XCTAssertTrue(over.isOver)
        XCTAssertEqual(over.overBy, dec("20"))
        XCTAssertNil(over.perDay)
        XCTAssertEqual(over.percentUsed, 120)

        let future = try XCTUnwrap(BudgetStatus(
            budget: dec("100"), spent: 0,
            month: date(2027, 1, 1, 0), now: date(2026, 12, 13), calendar: calendar
        ))
        XCTAssertEqual(future.phase, .future)
        XCTAssertNil(future.perDay)

        XCTAssertNil(BudgetStatus(budget: 0, spent: dec("5"), month: date(2026, 12, 1, 0), now: date(2026, 12, 13), calendar: calendar))
    }

    // MARK: Days

    func testDayGroupsNewestFirst() {
        struct Item { let name: String; let date: Date }
        let items = [
            Item(name: "a", date: date(2026, 12, 3, 9)),
            Item(name: "b", date: date(2026, 12, 5, 18)),
            Item(name: "c", date: date(2026, 12, 3, 20)),
            Item(name: "d", date: date(2026, 12, 5, 8)),
        ]
        let groups = Days.groups(items, date: \.date, calendar: calendar)
        XCTAssertEqual(groups.map(\.day), [date(2026, 12, 5, 0), date(2026, 12, 3, 0)])
        XCTAssertEqual(groups.map { $0.items.map(\.name) }, [["b", "d"], ["c", "a"]])
    }

    // MARK: Amount input

    func testAmountInputParsing() {
        XCTAssertEqual(AmountInput.parse("12"), dec("12"))
        XCTAssertEqual(AmountInput.parse("12,5"), dec("12.5"))
        XCTAssertEqual(AmountInput.parse(" 1 234,56 "), dec("1234.56"))
        XCTAssertEqual(AmountInput.parse("1\u{00A0}234.56"), dec("1234.56"))
        XCTAssertEqual(AmountInput.parse("1.234,56"), dec("1234.56"))
        XCTAssertEqual(AmountInput.parse("1,234.56"), dec("1234.56"))
        XCTAssertEqual(AmountInput.parse("1,234,567"), dec("1234567"))
        XCTAssertEqual(AmountInput.parse(",5"), dec("0.5"))
        XCTAssertEqual(AmountInput.parse("5."), dec("5"))

        XCTAssertNil(AmountInput.parse(""))
        XCTAssertNil(AmountInput.parse("."))
        XCTAssertNil(AmountInput.parse("-3"))
        XCTAssertNil(AmountInput.parse("abc"))
        XCTAssertNil(AmountInput.parse("12.345"))
        XCTAssertNil(AmountInput.parse("1,2,3"))
        XCTAssertNil(AmountInput.parse("1000000000"))
    }

    func testAmountTextGoesBackIntoTheField() {
        let czech = Locale(identifier: "cs_CZ")
        XCTAssertEqual(AmountInput.text(for: dec("1234.5"), locale: czech), "1234,50")
        XCTAssertEqual(AmountInput.text(for: dec("29"), locale: Locale(identifier: "en_US")), "29")
        XCTAssertEqual(AmountInput.parse(AmountInput.text(for: dec("1234.5"), locale: czech)), dec("1234.5"))
    }

    // MARK: CSV

    func testCSVWithCommasQuotesAndFormulas() {
        let rows = [
            CSV.Row(date: date(2026, 12, 5, 18), category: "Groceries", amount: dec("42.8"), currency: "EUR", note: "Pizza, \"large\""),
            CSV.Row(date: date(2026, 12, 3, 9), category: "=SUM(A1)", amount: dec("12.5"), currency: "USD", note: ""),
        ]
        let text = CSV.make(
            rows: rows,
            header: ["Date", "Category", "Amount", "Currency", "Note"],
            locale: Locale(identifier: "en_US"),
            calendar: calendar
        )
        XCTAssertEqual(
            text,
            "Date,Category,Amount,Currency,Note\r\n"
                + "2026-12-03,'=SUM(A1),12.50,USD,\r\n"
                + "2026-12-05,Groceries,42.80,EUR,\"Pizza, \"\"large\"\"\"\r\n"
        )
    }

    func testCSVUsesSemicolonWhereTheDecimalMarkIsAComma() {
        let rows = [
            CSV.Row(date: date(2026, 12, 1, 10), category: "Bydlení", amount: dec("1234.5"), currency: "CZK", note: "Nájem; prosinec"),
        ]
        let text = CSV.make(
            rows: rows,
            header: ["Datum", "Kategorie", "Částka", "Měna", "Poznámka"],
            locale: Locale(identifier: "cs_CZ"),
            calendar: calendar
        )
        XCTAssertEqual(text, "Datum;Kategorie;Částka;Měna;Poznámka\r\n2026-12-01;Bydlení;1234,50;CZK;\"Nájem; prosinec\"\r\n")
        XCTAssertEqual(CSV.fileName(for: date(2026, 3, 1, 0), calendar: calendar), "Expenses-2026-03.csv")
    }
}
