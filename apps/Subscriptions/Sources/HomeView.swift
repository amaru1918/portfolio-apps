import SwiftData
import SwiftUI

enum EditorTarget: Identifiable {
    case new
    case edit(Subscription)

    var id: String {
        switch self {
        case .new: "new"
        case .edit(let subscription): subscription.uid.uuidString
        }
    }
}

struct RootView: View {
    let demo: DemoScreen?
    let demoSubscription: Subscription?
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @State private var path: [Subscription]
    @State private var editor: EditorTarget?
    @State private var showBreakdown = false
    @State private var didRunDemo = false

    init(demo: DemoScreen?, demoSubscription: Subscription?) {
        self.demo = demo
        self.demoSubscription = demoSubscription
        let start = demo == .detail ? [demoSubscription].compactMap { $0 } : []
        _path = State(initialValue: start)
    }

    var body: some View {
        NavigationStack(path: $path) {
            HomeView(editor: $editor, showBreakdown: $showBreakdown)
                .navigationDestination(for: Subscription.self) { subscription in
                    SubscriptionDetailView(subscription: subscription, editor: $editor) { removed in
                        delete(removed)
                    }
                }
        }
        .sheet(item: $editor) { target in
            SubscriptionEditor(target: target)
        }
        .sheet(isPresented: $showBreakdown) {
            BreakdownView()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                Reminders.refresh(context)
            }
        }
        .task {
            guard let demo, !didRunDemo else { return }
            didRunDemo = true
            try? await Task.sleep(for: .milliseconds(500))
            switch demo {
            case .editor:
                if let demoSubscription { editor = .edit(demoSubscription) }
            case .breakdown:
                showBreakdown = true
            case .home, .detail, .homeDark:
                break
            }
        }
    }

    /// Leaves the detail screen first, then deletes, so the screen never shows a deleted item.
    private func delete(_ subscription: Subscription) {
        path.removeAll { $0.uid == subscription.uid }
        Task {
            try? await Task.sleep(for: .milliseconds(450))
            context.delete(subscription)
            try? context.save()
            Reminders.refresh(context)
        }
    }
}

struct HomeView: View {
    @Binding var editor: EditorTarget?
    @Binding var showBreakdown: Bool
    @Environment(\.modelContext) private var context
    @Query(sort: \Subscription.createdAt) private var subscriptions: [Subscription]

    private struct Entry {
        let subscription: Subscription
        let next: Date
        let days: Int
    }

    var body: some View {
        Group {
            if subscriptions.isEmpty {
                emptyState
            } else {
                list
            }
        }
        .background(Color.paper.ignoresSafeArea())
        .navigationTitle("Subscriptions")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    editor = .new
                } label: {
                    Label("Add Subscription", systemImage: "plus")
                }
            }
        }
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("No Subscriptions", systemImage: "calendar.badge.clock")
        } description: {
            Text("Add the services you pay for regularly. You will see what they cost per month and per year and when the next payment is due.")
        } actions: {
            Button {
                editor = .new
            } label: {
                Text("Add Subscription")
                    .foregroundStyle(Color.onAccent)
            }
            .buttonStyle(.borderedProminent)
        }
    }

    private var list: some View {
        let now = Date.now
        let entries = subscriptions
            .map { subscription in
                let next = subscription.nextCharge(now: now)
                return Entry(subscription: subscription, next: next, days: Billing.daysUntil(next, from: now))
            }
            .sorted { ($0.next, $0.subscription.name) < ($1.next, $1.subscription.name) }
        let totals = Totals.byCurrency(subscriptions.map(\.costItem))

        return List {
            Section {
                SummaryCard(
                    totals: totals,
                    count: subscriptions.count,
                    nextName: entries.first?.subscription.name,
                    nextDays: entries.first?.days
                ) {
                    showBreakdown = true
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }
            ForEach(UpcomingGroup.allCases) { group in
                let rows = entries.filter { UpcomingGroup.group(daysUntil: $0.days) == group }
                if !rows.isEmpty {
                    Section {
                        ForEach(rows, id: \.subscription.uid) { entry in
                            NavigationLink(value: entry.subscription) {
                                SubscriptionRow(subscription: entry.subscription, next: entry.next, days: entry.days, now: now)
                            }
                            .listRowBackground(Color.card)
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) {
                                    context.delete(entry.subscription)
                                    try? context.save()
                                    Reminders.refresh(context)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                                Button {
                                    editor = .edit(entry.subscription)
                                } label: {
                                    Label("Edit", systemImage: "pencil")
                                }
                                .tint(Color.softText)
                            }
                        }
                    } header: {
                        Text(group.title)
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .listSectionSpacing(.compact)
    }
}

/// The dark receipt at the top: what everything costs per month and per year.
struct SummaryCard: View {
    let totals: [CurrencyTotal]
    let count: Int
    let nextName: String?
    let nextDays: Int?
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("Per month")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Color.receiptSoft)
                    Spacer()
                    HStack(spacing: 4) {
                        Text("Breakdown")
                        Image(systemName: "chevron.right")
                    }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.receiptAccent)
                }
                if let main = totals.first {
                    Text(Money.text(main.monthly, main.currencyCode))
                        .font(.money(.largeTitle, weight: .bold))
                        .foregroundStyle(Color.receiptText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Per year")
                                .font(.caption)
                                .foregroundStyle(Color.receiptSoft)
                            Text(Money.text(main.yearly, main.currencyCode))
                                .font(.money(.headline))
                                .foregroundStyle(Color.receiptText)
                        }
                        Spacer()
                        Text("\(count) subscriptions")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(Color.receiptSoft)
                    }
                    ForEach(totals.dropFirst()) { other in
                        Text("+ \(Money.text(other.monthly, other.currencyCode)) per month")
                            .font(.money(.footnote, weight: .medium))
                            .foregroundStyle(Color.receiptSoft)
                    }
                }
                if let nextName, let nextDays {
                    PerforatedLine()
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.forward.circle.fill")
                            .foregroundStyle(Color.receiptAccent)
                            .accessibilityHidden(true)
                        Text("Next: \(nextName)")
                            .lineLimit(1)
                        Spacer(minLength: 8)
                        DayText.relative(nextDays)
                            .fontWeight(.semibold)
                    }
                    .font(.subheadline)
                    .foregroundStyle(Color.receiptText)
                }
            }
            .padding(20)
            .background(Color.receipt, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityHint(Text("Opens the cost breakdown"))
    }
}

struct SubscriptionRow: View {
    let subscription: Subscription
    let next: Date
    let days: Int
    let now: Date

    var body: some View {
        HStack(spacing: 14) {
            DateTile(date: next, colorIndex: subscription.colorIndex)
            VStack(alignment: .leading, spacing: 4) {
                Text(subscription.name)
                    .font(.headline)
                    .lineLimit(2)
                HStack(spacing: 4) {
                    Text(subscription.period.adjective)
                    Text(verbatim: "·")
                    DayText.relative(days)
                }
                .font(.subheadline)
                .foregroundStyle(Color.softText)
                if let trialEnd = subscription.activeTrialEnd(now: now) {
                    TrialBadge(end: trialEnd)
                }
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 2) {
                Text(Money.text(subscription.price, subscription.currencyCode))
                    .font(.money(.body))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(subscription.period.shortSuffix)
                    .font(.caption)
                    .foregroundStyle(Color.softText)
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}
