import SwiftData
import SwiftUI

struct SubscriptionDetailView: View {
    let subscription: Subscription
    @Binding var editor: EditorTarget?
    let onDelete: @MainActor (Subscription) -> Void
    @State private var confirmDelete = false

    var body: some View {
        let now = Date.now
        let payments = subscription.upcomingCharges(count: 4, now: now)
        let code = subscription.currencyCode
        ScrollView {
            VStack(spacing: 16) {
                header
                InfoCard {
                    if let next = payments.first {
                        LabeledRow(title: "Next payment") {
                            VStack(alignment: .trailing, spacing: 2) {
                                Text(DayText.long(next))
                                    .multilineTextAlignment(.trailing)
                                DayText.relative(Billing.daysUntil(next, from: now))
                                    .font(.footnote)
                                    .foregroundStyle(Color.tomato)
                            }
                        }
                    }
                    Divider()
                    LabeledRow(title: "Per month") {
                        Text(Money.text(subscription.monthlyCost, code))
                            .font(.money(.body))
                    }
                    LabeledRow(title: "Per year") {
                        Text(Money.text(subscription.yearlyCost, code))
                            .font(.money(.body))
                    }
                }
                if let trialEnd = subscription.activeTrialEnd(now: now) {
                    InfoCard {
                        Label("Free trial", systemImage: "hourglass")
                            .font(.headline)
                            .foregroundStyle(Color.trialAmber)
                        Text("Ends on \(DayText.long(trialEnd)). After that you pay \(Money.text(subscription.price, code)) \(subscription.period.perText).")
                            .font(.subheadline)
                            .foregroundStyle(Color.softText)
                    }
                }
                InfoCard {
                    Text("Upcoming Payments")
                        .font(.headline)
                    ForEach(payments, id: \.self) { date in
                        HStack {
                            Circle()
                                .fill(Palette.color(subscription.colorIndex))
                                .frame(width: 8, height: 8)
                                .accessibilityHidden(true)
                            Text(DayText.long(date))
                            Spacer()
                            Text(Money.text(subscription.price, code))
                                .font(.money(.subheadline))
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                InfoCard {
                    LabeledRow(title: "Reminder") {
                        if subscription.reminderDays > 0 {
                            Text("\(subscription.reminderDays) days before")
                        } else {
                            Text("Off")
                                .foregroundStyle(Color.softText)
                        }
                    }
                }
                Button(role: .destructive) {
                    confirmDelete = true
                } label: {
                    Label("Delete Subscription", systemImage: "trash")
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.bordered)
                .tint(Color.tomato)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .background(Color.paper.ignoresSafeArea())
        .navigationTitle(subscription.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Edit") {
                    editor = .edit(subscription)
                }
            }
        }
        .confirmationDialog(
            Text("Delete this subscription?"),
            isPresented: $confirmDelete,
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                onDelete(subscription)
            }
        } message: {
            Text("Its reminders will be removed too.")
        }
    }

    private var header: some View {
        VStack(spacing: 10) {
            Text(String(subscription.name.prefix(1)).uppercased())
                .font(.system(.largeTitle, design: .monospaced).weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 84, height: 84)
                .background(Palette.color(subscription.colorIndex), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                .accessibilityHidden(true)
            Text(subscription.name)
                .font(.title2.bold())
                .multilineTextAlignment(.center)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(Money.text(subscription.price, subscription.currencyCode))
                    .font(.money(.title3))
                Text(subscription.period.shortSuffix)
                    .font(.subheadline)
                    .foregroundStyle(Color.softText)
            }
            .accessibilityElement(children: .combine)
        }
        .padding(.top, 8)
        .frame(maxWidth: .infinity)
    }
}

struct LabeledRow<Value: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder var value: Value

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .foregroundStyle(Color.softText)
            Spacer(minLength: 12)
            value
        }
        .accessibilityElement(children: .combine)
    }
}
