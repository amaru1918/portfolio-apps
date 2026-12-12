import Foundation
import SwiftData

@Model
final class Subscription {
    var uid: UUID = UUID()
    var name: String = ""
    var price: Decimal = 0
    var currencyCode: String = "USD"
    var periodRaw: String = BillingPeriod.month.rawValue
    /// A payment date chosen by the user; later payments are counted from it.
    var nextBilling: Date = Date.now
    var colorIndex: Int = 0
    var isTrial: Bool = false
    var trialEnd: Date?
    /// Days before a payment or the end of a trial; 0 means no reminder.
    var reminderDays: Int = 0
    var createdAt: Date = Date.now

    init(
        name: String,
        price: Decimal,
        currencyCode: String,
        period: BillingPeriod,
        nextBilling: Date,
        colorIndex: Int = 0,
        isTrial: Bool = false,
        trialEnd: Date? = nil,
        reminderDays: Int = 0,
        createdAt: Date = .now
    ) {
        self.name = name
        self.price = price
        self.currencyCode = currencyCode
        self.periodRaw = period.rawValue
        self.nextBilling = nextBilling
        self.colorIndex = colorIndex
        self.isTrial = isTrial
        self.trialEnd = trialEnd
        self.reminderDays = reminderDays
        self.createdAt = createdAt
    }

    var period: BillingPeriod {
        get { BillingPeriod(rawValue: periodRaw) ?? .month }
        set { periodRaw = newValue.rawValue }
    }

    func nextCharge(now: Date = .now) -> Date {
        Billing.nextCharge(anchor: nextBilling, period: period, onOrAfter: now)
    }

    func upcomingCharges(count: Int, now: Date = .now) -> [Date] {
        Billing.charges(anchor: nextBilling, period: period, onOrAfter: now, count: count)
    }

    /// The end of the free trial, while it has not passed yet.
    func activeTrialEnd(now: Date = .now) -> Date? {
        guard isTrial, let trialEnd else { return nil }
        let calendar = Calendar.current
        return calendar.startOfDay(for: trialEnd) >= calendar.startOfDay(for: now) ? trialEnd : nil
    }

    var monthlyCost: Decimal { Cost.monthly(price, period) }
    var yearlyCost: Decimal { Cost.yearly(price, period) }

    var costItem: CostItem {
        CostItem(price: price, currencyCode: currencyCode, period: period)
    }

    var reminderSource: ReminderSource {
        ReminderSource(
            key: uid.uuidString,
            name: name,
            price: price,
            currencyCode: currencyCode,
            period: period,
            anchor: nextBilling,
            trialEnd: isTrial ? trialEnd : nil,
            daysBefore: reminderDays
        )
    }
}
