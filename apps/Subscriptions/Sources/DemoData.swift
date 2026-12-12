import Foundation
import SwiftData
import SwiftUI

/// Screens for App Store screenshots: launch with `-demoScreen N` (1…5).
enum DemoScreen: Int {
    case home = 1
    case detail
    case editor
    case homeDark
    case breakdown

    init?(arguments: [String]) {
        guard let index = arguments.firstIndex(of: "-demoScreen"),
              index + 1 < arguments.count,
              let number = Int(arguments[index + 1]) else { return nil }
        self.init(rawValue: number)
    }

    /// Demo runs never touch real notifications.
    static var isActive: Bool {
        DemoScreen(arguments: ProcessInfo.processInfo.arguments) != nil
    }

    var colorScheme: ColorScheme {
        self == .homeDark ? .dark : .light
    }
}

@MainActor
enum DemoData {
    /// Fills an in-memory store and returns the subscription the screen opens.
    static func fill(_ context: ModelContext, for screen: DemoScreen) -> Subscription? {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        func day(_ offset: Int) -> Date {
            calendar.date(byAdding: .day, value: offset, to: today) ?? today
        }

        let items: [Subscription] = [
            Subscription(name: "Cloud Storage 2 TB", price: 9.99, currencyCode: "EUR", period: .month,
                         nextBilling: day(1), colorIndex: 3, reminderDays: 1, createdAt: day(-200)),
            Subscription(name: "Coffee Club", price: 6.5, currencyCode: "EUR", period: .week,
                         nextBilling: day(3), colorIndex: 1, createdAt: day(-120)),
            Subscription(name: "Language Course", price: 59.99, currencyCode: "EUR", period: .year,
                         nextBilling: day(5), colorIndex: 2, isTrial: true, trialEnd: day(5),
                         reminderDays: 2, createdAt: day(-9)),
            Subscription(name: "Video Streaming", price: 13.99, currencyCode: "EUR", period: .month,
                         nextBilling: day(6), colorIndex: 0, reminderDays: 2, createdAt: day(-300)),
            Subscription(name: "Gym Membership", price: 39, currencyCode: "EUR", period: .month,
                         nextBilling: day(12), colorIndex: 6, reminderDays: 1, createdAt: day(-90)),
            Subscription(name: "Music Family", price: 17.99, currencyCode: "EUR", period: .month,
                         nextBilling: day(19), colorIndex: 5, createdAt: day(-400)),
            Subscription(name: "News Digest", price: 6.99, currencyCode: "USD", period: .month,
                         nextBilling: day(24), colorIndex: 7, createdAt: day(-60)),
            Subscription(name: "Photo Editor", price: 4.99, currencyCode: "EUR", period: .month,
                         nextBilling: day(27), colorIndex: 4, createdAt: day(-45)),
            Subscription(name: "Password Manager", price: 35.88, currencyCode: "EUR", period: .year,
                         nextBilling: day(47), colorIndex: 3, reminderDays: 3, createdAt: day(-500)),
        ]
        for item in items {
            context.insert(item)
        }
        try? context.save()

        switch screen {
        case .detail:
            return items.first { $0.name == "Video Streaming" }
        case .editor:
            return items.first { $0.name == "Language Course" }
        case .home, .homeDark, .breakdown:
            return nil
        }
    }
}
