import Foundation
import SwiftData

@Model
final class Deck {
    var name: String = ""
    /// BCP 47 code of the words on the front, used for pronunciation.
    var languageCode: String = "en-US"
    var createdAt: Date = Date.now
    @Relationship(deleteRule: .cascade, inverse: \Card.deck)
    var cards: [Card] = []

    init(name: String, languageCode: String, createdAt: Date = .now) {
        self.name = name
        self.languageCode = languageCode
        self.createdAt = createdAt
    }

    /// Cards in the order they were added.
    var sortedCards: [Card] {
        cards.sorted { $0.createdAt < $1.createdAt }
    }

    func progress(now: Date) -> DeckProgress {
        DeckProgress(cards: cards.map(\.state), now: now)
    }

    /// Cards to review now, in study order.
    func dueCards(now: Date) -> [Card] {
        let all = cards
        return StudyQueue.order(all.map(\.state), now: now).map { all[$0] }
    }
}

@Model
final class Card {
    var front: String = ""
    var back: String = ""
    var box: Int = 1
    var due: Date = Date.now
    var createdAt: Date = Date.now
    var lastReviewed: Date?
    var deck: Deck?

    init(front: String, back: String, box: Int = 1, due: Date = .now, createdAt: Date = .now) {
        self.front = front
        self.back = back
        self.box = box
        self.due = due
        self.createdAt = createdAt
    }

    var state: CardState {
        CardState(box: box, due: due, createdAt: createdAt)
    }

    func answer(known: Bool, now: Date = .now) {
        let outcome = Leitner.answer(box: box, known: known, now: now)
        box = outcome.box
        due = outcome.due
        lastReviewed = now
    }

    func resetProgress(now: Date = .now) {
        box = 1
        due = now
        lastReviewed = nil
    }
}
