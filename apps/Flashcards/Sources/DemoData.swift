import Foundation
import SwiftData
import SwiftUI

/// Screens for App Store screenshots: launch with `-demoScreen N` (1…5).
enum DemoScreen: Int {
    case decks = 1
    case deck
    case studyFront
    case studyBack
    case importWords

    init?(arguments: [String]) {
        guard let index = arguments.firstIndex(of: "-demoScreen"),
              index + 1 < arguments.count,
              let number = Int(arguments[index + 1]) else { return nil }
        self.init(rawValue: number)
    }

    var colorScheme: ColorScheme {
        self == .studyBack ? .dark : .light
    }

    /// The dark screenshot shows a card in the middle of a session.
    var studyStartIndex: Int {
        self == .studyBack ? 2 : 0
    }
}

@MainActor
enum DemoData {
    static let importText = """
    la piazza — square
    il ponte — bridge
    la chiesa — church
    il mercato — market
    la strada — street
    il porto — harbour
    il castello — castle
    il biglietto — ticket
    """

    private typealias Entry = (front: String, back: String, box: Int, dueInDays: Double)

    /// Fills an in-memory store and returns the deck the screen should open.
    static func fill(_ context: ModelContext, for screen: DemoScreen) -> Deck? {
        let now = Date.now

        let spanish = makeDeck("Spanish Basics", code: "es-ES", daysAgo: 40, now: now, context: context, entries: [
            ("la mariposa", "butterfly", 1, -2),
            ("el desayuno", "breakfast", 1, -1),
            ("la biblioteca", "library", 2, -1),
            ("aprender", "to learn", 2, -0.5),
            ("el viaje", "journey, trip", 3, -0.3),
            ("la llave", "key", 3, -0.2),
            ("siempre", "always", 4, -0.1),
            ("el gato", "cat", 5, 10),
            ("el perro", "dog", 5, 12),
            ("la casa", "house", 5, 8),
            ("gracias", "thank you", 5, 14),
            ("el agua", "water", 4, 5),
            ("la mañana", "morning", 4, 3),
            ("el libro", "book", 4, 6),
            ("la ventana", "window", 3, 2),
            ("la cocina", "kitchen", 3, 3),
            ("el tiempo", "weather; time", 3, 1),
            ("despacio", "slowly", 2, 1),
            ("la cuenta", "the bill", 2, 1),
            ("el mercado", "market", 2, 2),
            ("todavía", "still, yet", 1, 1),
            ("la sonrisa", "smile", 1, 1),
            ("el sueño", "dream; sleep", 2, 1),
            ("la tienda", "shop", 3, 2),
        ])

        makeDeck("French Café", code: "fr-FR", daysAgo: 30, now: now, context: context, entries: [
            ("un café", "a coffee", 5, 9),
            ("un croissant", "a croissant", 5, 11),
            ("l’addition", "the bill", 4, -0.4),
            ("la terrasse", "terrace", 3, 2),
            ("un verre d’eau", "a glass of water", 4, 4),
            ("le sucre", "sugar", 5, 7),
            ("une tasse", "a cup", 2, -0.2),
            ("le serveur", "waiter", 5, 13),
            ("sur place", "to eat in", 4, 5),
            ("à emporter", "to take away", 3, 1),
            ("le thé", "tea", 5, 6),
            ("un gâteau", "a cake", 4, 3),
        ])

        makeDeck("German Verbs", code: "de-DE", daysAgo: 21, now: now, context: context, entries: [
            ("gehen", "to go", 3, 2),
            ("machen", "to do, to make", 2, -0.5),
            ("sehen", "to see", 3, 1),
            ("kommen", "to come", 4, 4),
            ("sprechen", "to speak", 2, -0.3),
            ("schreiben", "to write", 1, -0.2),
            ("lesen", "to read", 3, 2),
            ("finden", "to find", 2, 1),
            ("denken", "to think", 1, -0.1),
            ("wissen", "to know", 2, -0.1),
            ("helfen", "to help", 4, 6),
            ("bleiben", "to stay", 1, 1),
            ("fahren", "to drive", 3, 3),
            ("arbeiten", "to work", 2, 1),
            ("verstehen", "to understand", 1, -0.4),
        ])

        let italian = makeDeck("Italian for Travel", code: "it-IT", daysAgo: 9, now: now, context: context, entries: [
            ("il biglietto", "ticket", 2, 1),
            ("la stazione", "station", 2, 2),
            ("il treno", "train", 1, 1),
            ("l’albergo", "hotel", 3, 3),
            ("la spiaggia", "beach", 1, 1),
            ("il museo", "museum", 2, 1),
        ])

        makeDeck("Japanese Greetings", code: "ja-JP", daysAgo: 4, now: now, context: context, entries: [
            ("こんにちは", "hello", 5, 9),
            ("ありがとう", "thank you", 5, 12),
            ("おはよう", "good morning", 4, 3),
            ("こんばんは", "good evening", 3, 2),
            ("さようなら", "goodbye", 4, 5),
            ("すみません", "excuse me", 3, 1),
            ("おやすみ", "good night", 2, -0.2),
            ("はじめまして", "nice to meet you", 2, 1),
        ])

        try? context.save()

        switch screen {
        case .decks:
            return nil
        case .deck, .studyFront, .studyBack:
            return spanish
        case .importWords:
            return italian
        }
    }

    @discardableResult
    private static func makeDeck(
        _ name: String,
        code: String,
        daysAgo: Double,
        now: Date,
        context: ModelContext,
        entries: [Entry]
    ) -> Deck {
        let day = 86_400.0
        let created = now.addingTimeInterval(-daysAgo * day)
        let deck = Deck(name: name, languageCode: code, createdAt: created)
        context.insert(deck)
        for (offset, entry) in entries.enumerated() {
            let card = Card(
                front: entry.front,
                back: entry.back,
                box: entry.box,
                due: now.addingTimeInterval(entry.dueInDays * day),
                createdAt: created.addingTimeInterval(Double(offset) * 60)
            )
            context.insert(card)
            deck.cards.append(card)
        }
        return deck
    }
}
