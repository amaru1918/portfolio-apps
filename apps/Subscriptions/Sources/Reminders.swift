import Foundation
import os
import SwiftData
import UserNotifications

/// Local notifications before payments and before the end of free trials. Nothing leaves the device.
enum Reminders {
    /// Bumped on every reschedule, so an older run stops adding notifications.
    private static let generation = OSAllocatedUnfairLock(initialState: 0)

    static func authorizationStatus() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    /// Shows the system prompt. Called only when the user turns a reminder on.
    static func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    /// Replaces all scheduled reminders with fresh ones for the saved subscriptions.
    @MainActor
    static func refresh(_ context: ModelContext) {
        guard !DemoScreen.isActive else { return }
        let subscriptions = (try? context.fetch(FetchDescriptor<Subscription>())) ?? []
        let sources = subscriptions.map(\.reminderSource)
        Task {
            await schedule(sources, now: .now)
        }
    }

    static func schedule(_ sources: [ReminderSource], now: Date) async {
        let run = generation.withLock { (value: inout Int) -> Int in
            value += 1
            return value
        }
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()

        let items = ReminderPlan.items(for: sources, now: now)
        guard !items.isEmpty else { return }
        let status = await center.notificationSettings().authorizationStatus
        guard status == .authorized || status == .provisional || status == .ephemeral else { return }

        let calendar = Calendar.current
        for item in items {
            guard generation.withLock({ $0 }) == run else { return }
            let source = sources[item.sourceIndex]
            let content = UNMutableNotificationContent()
            content.title = source.name
            content.body = message(for: item, source: source)
            content.sound = .default
            let moment = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: item.fireDate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: moment, repeats: false)
            let request = UNNotificationRequest(identifier: item.identifier, content: content, trigger: trigger)
            try? await center.add(request)
        }
    }

    static func message(for item: ReminderItem, source: ReminderSource) -> String {
        let amount = Money.text(source.price, source.currencyCode)
        let date = item.eventDate.formatted(.dateTime.weekday(.wide).day().month(.wide))
        switch item.kind {
        case .payment:
            return String(localized: "\(amount) will be charged on \(date).")
        case .trialEnd:
            return String(localized: "Your free trial ends on \(date). After that you pay \(amount) \(source.period.perText).")
        }
    }
}
