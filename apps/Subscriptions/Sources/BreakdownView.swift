import SwiftData
import SwiftUI

/// What each subscription adds to the monthly total, one block per currency.
struct BreakdownView: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Subscription.createdAt) private var subscriptions: [Subscription]

    var body: some View {
        let totals = Totals.byCurrency(subscriptions.map(\.costItem))
        NavigationStack {
            Group {
                if totals.isEmpty {
                    ContentUnavailableView {
                        Label("No Subscriptions", systemImage: "chart.bar.xaxis")
                    } description: {
                        Text("Add a subscription to see what it costs per month.")
                    }
                } else {
                    List {
                        ForEach(totals) { total in
                            Section {
                                TotalHeader(total: total)
                                ForEach(items(in: total.currencyCode), id: \.uid) { subscription in
                                    ShareRow(
                                        subscription: subscription,
                                        share: share(of: subscription, in: total)
                                    )
                                }
                            } header: {
                                Text(CurrencyCatalog.name(total.currencyCode))
                            } footer: {
                                if total.id == totals.last?.id {
                                    Text("Weekly prices count 52 times a year, monthly 12 times and yearly once; the year is then divided by 12. Currencies are not converted, because rates need the internet.")
                                }
                            }
                            .listRowBackground(Color.card)
                        }
                    }
                    .scrollContentBackground(.hidden)
                }
            }
            .background(Color.paper.ignoresSafeArea())
            .navigationTitle("Cost Breakdown")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func items(in code: String) -> [Subscription] {
        subscriptions
            .filter { $0.currencyCode.uppercased() == code }
            .sorted { $0.yearlyCost > $1.yearlyCost }
    }

    private func share(of subscription: Subscription, in total: CurrencyTotal) -> Double {
        guard total.yearly > 0 else { return 0 }
        return NSDecimalNumber(decimal: subscription.yearlyCost / total.yearly).doubleValue
    }
}

private struct TotalHeader: View {
    let total: CurrencyTotal

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Per month")
                    .font(.caption)
                    .foregroundStyle(Color.softText)
                Text(Money.text(total.monthly, total.currencyCode))
                    .font(.money(.title2, weight: .bold))
                    .foregroundStyle(Color.tomato)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text("Per year")
                    .font(.caption)
                    .foregroundStyle(Color.softText)
                Text(Money.text(total.yearly, total.currencyCode))
                    .font(.money(.headline))
            }
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }
}

private struct ShareRow: View {
    let subscription: Subscription
    let share: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(subscription.name)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Spacer(minLength: 8)
                Text(Money.text(subscription.monthlyCost, subscription.currencyCode))
                    .font(.money(.subheadline))
                Text(share, format: .percent.precision(.fractionLength(0)))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(Color.softText)
                    .frame(minWidth: 40, alignment: .trailing)
            }
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.softText.opacity(0.15))
                    Capsule()
                        .fill(Palette.color(subscription.colorIndex))
                        .frame(width: max(6, proxy.size.width * share))
                }
            }
            .frame(height: 8)
            .accessibilityHidden(true)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}
