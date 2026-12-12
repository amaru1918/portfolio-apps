import XCTest
@testable import Flashcards

final class FlashcardsTests: XCTestCase {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Prague") ?? .gmt
        return calendar
    }()

    private func date(_ day: Int, _ hour: Int = 0, month: Int = 1) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour)) ?? .distantPast
    }

    // MARK: - Leitner

    func testIntervalsDoubleAndBoxesAreClamped() {
        XCTAssertEqual((1...5).map(Leitner.intervalDays(forBox:)), [1, 2, 4, 8, 16])
        XCTAssertEqual(Leitner.clamped(0), 1)
        XCTAssertEqual(Leitner.clamped(9), 5)
    }

    func testKnownCardMovesUpOneBoxAndWaitsFromMidnight() {
        let evening = date(10, 21)
        XCTAssertEqual(
            Leitner.answer(box: 1, known: true, now: evening, calendar: calendar),
            Leitner.Outcome(box: 2, due: date(12))
        )
        XCTAssertEqual(
            Leitner.answer(box: 4, known: true, now: evening, calendar: calendar),
            Leitner.Outcome(box: 5, due: date(26))
        )
    }

    func testLastBoxStaysLast() {
        XCTAssertEqual(
            Leitner.answer(box: 5, known: true, now: date(10, 9), calendar: calendar),
            Leitner.Outcome(box: 5, due: date(26))
        )
    }

    func testForgottenCardGoesBackToFirstBoxForTomorrow() {
        XCTAssertEqual(
            Leitner.answer(box: 4, known: false, now: date(10, 9), calendar: calendar),
            Leitner.Outcome(box: 1, due: date(11))
        )
    }

    // MARK: - Queue and progress

    func testQueueHasOnlyDueCardsLowestBoxFirst() {
        let now = date(10, 12)
        let cards = [
            CardState(box: 3, due: date(9), createdAt: date(1)),   // due
            CardState(box: 1, due: date(15), createdAt: date(1)),  // later
            CardState(box: 1, due: date(10, 8), createdAt: date(2)), // due
            CardState(box: 1, due: date(8), createdAt: date(3)),   // due, waited longest
            CardState(box: 2, due: now, createdAt: date(4)),       // due exactly now
        ]
        XCTAssertEqual(StudyQueue.order(cards, now: now), [3, 2, 4, 0])
    }

    func testProgressCountsBoxesDueAndMastery() {
        let now = date(10, 12)
        let cards = [
            CardState(box: 1, due: date(9), createdAt: now),
            CardState(box: 1, due: date(13), createdAt: now),
            CardState(box: 3, due: date(11), createdAt: now),
            CardState(box: 5, due: date(20), createdAt: now),
        ]
        let progress = DeckProgress(cards: cards, now: now)
        XCTAssertEqual(progress.boxCounts, [2, 0, 1, 0, 1])
        XCTAssertEqual(progress.total, 4)
        XCTAssertEqual(progress.due, 1)
        XCTAssertEqual(progress.learned, 1)
        XCTAssertEqual(progress.nextDue, date(11))
        XCTAssertEqual(progress.mastery, 6.0 / 16.0, accuracy: 0.0001)
        XCTAssertEqual(DeckProgress(cards: [], now: now).mastery, 0)
    }

    // MARK: - Import

    func testImportSplitsOnDashesTabsAndEquals() {
        let text = """
        gato — cat
          perro –  dog

        casa\thouse
        agua = water
        la mesa - table
        """
        let result = CardImport.parse(text)
        XCTAssertEqual(result.pairs, [
            .init(front: "gato", back: "cat"),
            .init(front: "perro", back: "dog"),
            .init(front: "casa", back: "house"),
            .init(front: "agua", back: "water"),
            .init(front: "la mesa", back: "table"),
        ])
        XCTAssertEqual(result.skippedLines, 0)
    }

    func testImportKeepsHyphenatedWordsAndCountsBadLines() {
        let result = CardImport.parse("e-mail — e-mail\nwell-known — dobře známý\njust a word\n— no front\nno back —")
        XCTAssertEqual(result.pairs, [
            .init(front: "e-mail", back: "e-mail"),
            .init(front: "well-known", back: "dobře známý"),
        ])
        XCTAssertEqual(result.skippedLines, 3)
    }

    func testImportDropsCardsAlreadyInDeckAndRepeats() {
        let pairs: [CardImport.Pair] = [
            .init(front: "Gato", back: "Cat"),
            .init(front: "perro", back: "dog"),
            .init(front: "perro", back: "DOG"),
            .init(front: "perro", back: "hound"),
        ]
        let existing: [CardImport.Pair] = [.init(front: "gato ", back: "cat")]
        XCTAssertEqual(CardImport.newPairs(pairs, existing: existing), [
            .init(front: "perro", back: "dog"),
            .init(front: "perro", back: "hound"),
        ])
    }
}
