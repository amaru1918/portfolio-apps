import Foundation

/// Leitner system with five boxes. A known card moves up one box,
/// a forgotten card goes back to box 1. Higher boxes come back less often.
enum Leitner {
    static let boxCount = 5

    static func clamped(_ box: Int) -> Int {
        min(max(box, 1), boxCount)
    }

    /// Days until the next review once a card lands in a box: 1, 2, 4, 8, 16.
    static func intervalDays(forBox box: Int) -> Int {
        1 << (clamped(box) - 1)
    }

    struct Outcome: Equatable {
        var box: Int
        var due: Date
    }

    /// Where a card goes after an answer. The next review starts at midnight,
    /// so a card is ready in the morning, not at the exact hour of the last session.
    static func answer(box: Int, known: Bool, now: Date, calendar: Calendar = .current) -> Outcome {
        let newBox = known ? min(clamped(box) + 1, boxCount) : 1
        let today = calendar.startOfDay(for: now)
        let due = calendar.date(byAdding: .day, value: intervalDays(forBox: newBox), to: today) ?? now
        return Outcome(box: newBox, due: due)
    }

    static func isDue(_ due: Date, now: Date) -> Bool {
        due <= now
    }
}

/// What the scheduling logic needs to know about a card.
struct CardState: Equatable {
    var box: Int
    var due: Date
    var createdAt: Date
}

enum StudyQueue {
    /// Indices of the cards to review now: the lowest box first,
    /// then the card that has waited longest, then the oldest card.
    static func order(_ cards: [CardState], now: Date) -> [Int] {
        cards.indices
            .filter { Leitner.isDue(cards[$0].due, now: now) }
            .sorted { first, second in
                let a = cards[first]
                let b = cards[second]
                if a.box != b.box { return a.box < b.box }
                if a.due != b.due { return a.due < b.due }
                if a.createdAt != b.createdAt { return a.createdAt < b.createdAt }
                return first < second
            }
    }
}

struct DeckProgress: Equatable {
    /// Number of cards in boxes 1…5.
    var boxCounts: [Int]
    /// Cards ready for review now.
    var due: Int
    /// The earliest review among cards that are not due yet.
    var nextDue: Date?

    init(cards: [CardState], now: Date) {
        var counts = Array(repeating: 0, count: Leitner.boxCount)
        var due = 0
        var next: Date?
        for card in cards {
            counts[Leitner.clamped(card.box) - 1] += 1
            if Leitner.isDue(card.due, now: now) {
                due += 1
            } else if next.map({ card.due < $0 }) ?? true {
                next = card.due
            }
        }
        boxCounts = counts
        self.due = due
        nextDue = next
    }

    var total: Int {
        boxCounts.reduce(0, +)
    }

    /// Cards in the last box.
    var learned: Int {
        boxCounts[Leitner.boxCount - 1]
    }

    /// 0…1: how far the cards have moved through the boxes.
    var mastery: Double {
        guard total > 0 else { return 0 }
        let steps = boxCounts.enumerated().reduce(0) { $0 + $1.offset * $1.element }
        return Double(steps) / Double(total * (Leitner.boxCount - 1))
    }
}

enum TextKey {
    /// Trims the text and collapses runs of spaces, tabs and line breaks.
    static func clean(_ text: String) -> String {
        text.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    }

    /// Comparison key: clean and case-insensitive.
    static func key(_ text: String) -> String {
        clean(text).lowercased()
    }
}

/// Turns pasted lines like "gato — cat" into cards.
enum CardImport {
    struct Pair: Equatable, Hashable {
        var front: String
        var back: String
    }

    struct Result: Equatable {
        var pairs: [Pair]
        /// Non-empty lines without a separator or without one of the sides.
        var skippedLines: Int
    }

    /// Dashes and tabs win; a spaced hyphen or "=" is used only when they are missing,
    /// so words like "e-mail" or "well-known" stay whole.
    static let strongSeparators = ["—", "–", "\t"]
    static let weakSeparators = [" - ", " = "]

    static func parse(_ text: String) -> Result {
        var pairs: [Pair] = []
        var skipped = 0
        for rawLine in text.split(whereSeparator: \.isNewline) {
            let line = String(rawLine)
            if TextKey.clean(line).isEmpty { continue }
            if let pair = split(line) {
                pairs.append(pair)
            } else {
                skipped += 1
            }
        }
        return Result(pairs: pairs, skippedLines: skipped)
    }

    static func split(_ line: String) -> Pair? {
        for separators in [strongSeparators, weakSeparators] {
            let hits = separators.compactMap { line.range(of: $0) }
            guard let first = hits.min(by: { $0.lowerBound < $1.lowerBound }) else { continue }
            let front = TextKey.clean(String(line[..<first.lowerBound]))
            let back = TextKey.clean(String(line[first.upperBound...]))
            guard !front.isEmpty, !back.isEmpty else { return nil }
            return Pair(front: front, back: back)
        }
        return nil
    }

    /// Drops pairs that are already in the deck or repeat earlier lines.
    static func newPairs(_ pairs: [Pair], existing: [Pair]) -> [Pair] {
        var seen = Set(existing.map(identity))
        var result: [Pair] = []
        for pair in pairs where seen.insert(identity(pair)).inserted {
            result.append(pair)
        }
        return result
    }

    private static func identity(_ pair: Pair) -> String {
        TextKey.key(pair.front) + "\u{1F}" + TextKey.key(pair.back)
    }
}
