import SwiftUI
import SwiftData
import Charts

struct CategoryRoute: Hashable {
    var categoryID: UUID?
    var month: Date
}

enum ExpenseTarget: Identifiable {
    case new(Date)
    case edit(Expense)

    var id: String {
        switch self {
        case .new(let date): "new-\(date.timeIntervalSinceReferenceDate)"
        case .edit(let expense): "edit-\(expense.uid.uuidString)"
        }
    }
}

struct RootView: View {
    let demo: DemoScreen?

    @Environment(\.modelContext) private var context
    @Query(sort: \Expense.date, order: .reverse) private var expenses: [Expense]
    @Query(sort: [SortDescriptor(\ExpenseCategory.sortOrder), SortDescriptor(\ExpenseCategory.createdAt)])
    private var categories: [ExpenseCategory]
    @AppStorage(Prefs.currencyKey) private var storedCurrency = ""
    @AppStorage(Prefs.budgetKey) private var budgetText = ""

    @State private var month = MonthMath.start(of: .now, calendar: .current)
    @State private var path: [CategoryRoute] = []
    @State private var editor: ExpenseTarget?
    @State private var showSettings = false
    @State private var pendingDelete: Expense?
    @State private var demoStarted = false

    private var currency: String { Prefs.currency(from: storedCurrency) }

    private var budget: Decimal? {
        guard let value = AmountInput.parse(budgetText), value > 0 else { return nil }
        return value
    }

    var body: some View {
        NavigationStack(path: $path) {
            MonthScreen(
                month: $month,
                expenses: expenses,
                currency: currency,
                budget: budget,
                onAdd: { editor = .new(MonthMath.defaultDate(for: month, now: .now, calendar: .current)) },
                onEdit: { editor = .edit($0) },
                onDelete: { pendingDelete = $0 },
                onSettings: { showSettings = true }
            )
            .navigationDestination(for: CategoryRoute.self) { route in
                CategoryDetailView(
                    route: route,
                    expenses: expenses,
                    categories: categories,
                    currency: currency,
                    onEdit: { editor = .edit($0) },
                    onDelete: { pendingDelete = $0 }
                )
            }
        }
        .sheet(item: $editor) { target in
            ExpenseEditor(target: target, defaultCurrency: currency) { date in
                month = MonthMath.start(of: date, calendar: .current)
            }
        }
        .sheet(isPresented: $showSettings) {
            SettingsView(month: month)
        }
        .confirmationDialog(
            "Delete this expense?",
            isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
            titleVisibility: .visible,
            presenting: pendingDelete
        ) { expense in
            Button("Delete", role: .destructive) { delete(expense) }
        } message: { _ in
            Text("This can't be undone.")
        }
        .task { await startDemo() }
    }

    private func delete(_ expense: Expense) {
        context.delete(expense)
        try? context.save()
        pendingDelete = nil
    }

    private func startDemo() async {
        guard let demo, !demoStarted else { return }
        demoStarted = true
        switch demo {
        case .category:
            let groceries = categories.first { $0.defaultKey == DefaultCategory.groceries.rawValue }
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                path = [CategoryRoute(categoryID: groceries?.uid, month: month)]
            }
        case .editor:
            try? await Task.sleep(for: .milliseconds(500))
            if let target = expenses.first(where: { $0.note == DemoData.editorNote }) ?? expenses.first {
                editor = .edit(target)
            }
        case .settings:
            try? await Task.sleep(for: .milliseconds(500))
            showSettings = true
        case .month, .monthDark:
            break
        }
    }
}

// MARK: - Month screen

struct CategorySlice: Identifiable {
    let id: String
    let categoryID: UUID?
    let look: CategoryLook
    let amount: Decimal
    let fraction: Double
    let percent: Int

    var value: Double { amount.doubleValue }
}

struct MonthSummary {
    let items: [Expense]
    let mainTotal: Decimal
    let others: [CurrencyAmount]
    let slices: [CategorySlice]
    let days: [DayGroup<Expense>]

    init(month: Date, expenses: [Expense], currency: String, calendar: Calendar) {
        let bounds = MonthMath.range(of: month, calendar: calendar)
        let items = expenses.filter { bounds.contains($0.date) }
        self.items = items

        let mainCode = currency.uppercased()
        let totals = Totals.byCurrency(items.map(\.money), main: mainCode)
        mainTotal = totals.first { $0.code == mainCode }?.amount ?? 0
        others = totals.filter { $0.code != mainCode }

        var lookup: [UUID: ExpenseCategory] = [:]
        for item in items {
            if let category = item.category { lookup[category.uid] = category }
        }
        let inMain = items.filter { $0.currencyCode.uppercased() == mainCode }
        let shares = Breakdown.shares(inMain.map { (key: $0.category?.uid, amount: $0.amount) })
        let percents = Breakdown.percents(shares.map(\.fraction))
        slices = zip(shares, percents).map { share, percent in
            CategorySlice(
                id: share.key?.uuidString ?? "none",
                categoryID: share.key,
                look: CategoryLook(share.key.flatMap { lookup[$0] }),
                amount: share.amount,
                fraction: share.fraction,
                percent: percent
            )
        }
        days = Days.groups(items, date: \.date, calendar: calendar)
    }
}

struct MonthScreen: View {
    @Binding var month: Date
    let expenses: [Expense]
    let currency: String
    let budget: Decimal?
    let onAdd: () -> Void
    let onEdit: (Expense) -> Void
    let onDelete: (Expense) -> Void
    let onSettings: () -> Void

    var body: some View {
        let calendar = Calendar.current
        let summary = MonthSummary(month: month, expenses: expenses, currency: currency, calendar: calendar)
        let status = budget.flatMap {
            BudgetStatus(budget: $0, spent: summary.mainTotal, month: month, now: .now, calendar: calendar)
        }
        let thisMonth = MonthMath.start(of: .now, calendar: calendar)

        ScrollView {
            VStack(spacing: 16) {
                HeroCard(summary: summary, currency: currency, budget: status, onSetBudget: onSettings)

                if month != thisMonth {
                    Button {
                        withAnimation(.snappy) { month = thisMonth }
                    } label: {
                        Label("Back to This Month", systemImage: "arrow.uturn.backward")
                            .font(.subheadline.weight(.semibold))
                    }
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                }

                if summary.items.isEmpty {
                    EmptyMonthCard(isCurrent: month == thisMonth)
                } else {
                    if !summary.slices.isEmpty {
                        CategoryCard(
                            slices: summary.slices,
                            month: month,
                            currency: currency,
                            showsCurrencyNote: !summary.others.isEmpty
                        )
                    }
                    ForEach(summary.days, id: \.day) { group in
                        DayCard(group: group, currency: currency, titleIsNote: false, onEdit: onEdit, onDelete: onDelete)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 112)
        }
        .background(Color.page.ignoresSafeArea())
        .overlay(alignment: .bottomTrailing) {
            AddButton(action: onAdd)
                .padding(.trailing, 20)
                .padding(.bottom, 12)
        }
        .navigationTitle(Text(verbatim: DayText.month(month)))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button(action: onSettings) {
                    Image(systemName: "gearshape")
                }
                .accessibilityLabel("Settings")
            }
            ToolbarItem(placement: .principal) {
                MonthSwitcher(month: $month)
            }
            ToolbarItem(placement: .topBarTrailing) {
                let file = Export.file(month: month, expenses: summary.items)
                ShareLink(item: file, preview: SharePreview(file.fileName, image: Image(systemName: "tablecells"))) {
                    Image(systemName: "square.and.arrow.up")
                }
                .disabled(summary.items.isEmpty)
                .accessibilityLabel("Export Month as CSV")
            }
        }
    }
}

struct MonthSwitcher: View {
    @Binding var month: Date

    var body: some View {
        HStack(spacing: 2) {
            Button { shift(-1) } label: {
                Image(systemName: "chevron.left")
                    .font(.body.weight(.semibold))
                    .frame(width: 34, height: 34)
            }
            .accessibilityLabel("Previous Month")

            Text(verbatim: DayText.month(month))
                .font(.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(minWidth: 132)
                .contentTransition(.numericText())

            Button { shift(1) } label: {
                Image(systemName: "chevron.right")
                    .font(.body.weight(.semibold))
                    .frame(width: 34, height: 34)
            }
            .accessibilityLabel("Next Month")
        }
    }

    private func shift(_ value: Int) {
        withAnimation(.snappy) {
            month = MonthMath.adding(value, to: month, calendar: .current)
        }
    }
}

struct HeroCard: View {
    let summary: MonthSummary
    let currency: String
    let budget: BudgetStatus?
    let onSetBudget: () -> Void

    @ScaledMetric(relativeTo: .largeTitle) private var amountSize: CGFloat = 46

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                Text("Spent")
                    .font(.subheadline.weight(.semibold))
                Spacer(minLength: 8)
                Text("\(summary.items.count) expenses")
                    .font(.subheadline)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: Money.text(summary.mainTotal, currency))
                    .font(.system(size: amountSize, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .contentTransition(.numericText())
                if !summary.others.isEmpty {
                    Text(verbatim: "+ " + Money.list(summary.others))
                        .font(.footnote.weight(.semibold))
                        .monospacedDigit()
                }
            }

            if let budget {
                BudgetMeter(status: budget, currency: currency)
            } else {
                Button(action: onSetBudget) {
                    Label("Set a Monthly Budget", systemImage: "target")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(.white.opacity(0.18), in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .foregroundStyle(.white)
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack(alignment: .topTrailing) {
                LinearGradient(
                    colors: [Color.heroTop, Color.heroBottom],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                Circle()
                    .strokeBorder(.white.opacity(0.10), lineWidth: 30)
                    .frame(width: 240, height: 240)
                    .offset(x: 90, y: -100)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
    }
}

struct BudgetMeter: View {
    let status: BudgetStatus
    let currency: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                headline
                    .font(.headline)
                    .monospacedDigit()
                Spacer(minLength: 8)
                Text("of \(Money.text(status.budget, currency))")
                    .font(.subheadline)
                    .monospacedDigit()
            }
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.22))
                    Capsule()
                        .fill(status.isOver ? Color.overBudget : Color.white)
                        .frame(width: fillWidth(geometry.size.width))
                }
            }
            .frame(height: 10)
            detail
                .font(.footnote)
                .monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }

    private var headline: Text {
        if status.isOver {
            return Text("\(Money.text(status.overBy, currency)) over budget")
        }
        if status.phase == .past {
            return Text("\(Money.text(status.remaining, currency)) under budget")
        }
        return Text("\(Money.text(status.remaining, currency)) left")
    }

    private var detail: Text {
        if let perDay = status.perDay {
            return Text("About \(Money.text(perDay, currency)) a day until the end of the month")
        }
        return Text("\(status.percentUsed)% of the budget used")
    }

    private func fillWidth(_ width: CGFloat) -> CGFloat {
        guard status.spent > 0 else { return 0 }
        return max(width * min(max(status.fraction, 0), 1), 10)
    }
}

struct CategoryCard: View {
    let slices: [CategorySlice]
    let month: Date
    let currency: String
    let showsCurrencyNote: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("By Category")
                .font(.title3.weight(.bold))
                .accessibilityAddTraits(.isHeader)

            Chart(slices) { slice in
                SectorMark(angle: .value("Amount", slice.value), innerRadius: .ratio(0.64), angularInset: 1.5)
                    .cornerRadius(5)
                    .foregroundStyle(slice.look.color)
            }
            .chartLegend(.hidden)
            .chartBackground { proxy in
                GeometryReader { geometry in
                    if let plot = proxy.plotFrame, let top = slices.first {
                        let frame = geometry[plot]
                        VStack(spacing: 2) {
                            Text(verbatim: Money.percent(top.percent))
                                .font(.system(.title, design: .rounded, weight: .bold))
                                .monospacedDigit()
                            Text(verbatim: top.look.name)
                                .font(.footnote.weight(.medium))
                                .foregroundStyle(Color.quiet)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                        .frame(maxWidth: frame.width * 0.5)
                        .position(x: frame.midX, y: frame.midY)
                    }
                }
            }
            .frame(height: 210)
            .accessibilityHidden(true)

            VStack(spacing: 0) {
                ForEach(Array(slices.enumerated()), id: \.element.id) { index, slice in
                    if index > 0 {
                        Divider().padding(.leading, 48)
                    }
                    NavigationLink(value: CategoryRoute(categoryID: slice.categoryID, month: month)) {
                        SliceRow(slice: slice, currency: currency)
                    }
                    .buttonStyle(.plain)
                }
            }

            if showsCurrencyNote {
                Text("Only expenses in \(currency) count toward the chart and budget.")
                    .font(.footnote)
                    .foregroundStyle(Color.quiet)
            }
        }
        .padding(18)
        .background(Color.panel, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}

struct SliceRow: View {
    let slice: CategorySlice
    let currency: String

    var body: some View {
        HStack(spacing: 12) {
            CategoryIcon(look: slice.look, size: 36)
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(verbatim: slice.look.name)
                        .font(.body.weight(.medium))
                        .foregroundStyle(Color.primary)
                    Spacer(minLength: 8)
                    Text(verbatim: Money.text(slice.amount, currency))
                        .font(.body.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(Color.primary)
                }
                ShareBar(fraction: slice.fraction, color: slice.look.color)
            }
            Text(verbatim: Money.percent(slice.percent))
                .font(.caption.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(Color.quiet)
                .frame(minWidth: 38, alignment: .trailing)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 10)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(slice.look.name), \(Money.text(slice.amount, currency)), \(Money.percent(slice.percent))"))
        .accessibilityHint("Shows the expenses in this category")
    }
}

struct DayCard: View {
    let group: DayGroup<Expense>
    let currency: String
    let titleIsNote: Bool
    let onEdit: (Expense) -> Void
    let onDelete: (Expense) -> Void

    var body: some View {
        let totals = Totals.byCurrency(group.items.map(\.money), main: currency)
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text(verbatim: DayText.title(for: group.day))
                    .font(.subheadline.weight(.bold))
                Spacer(minLength: 8)
                Text(verbatim: Money.list(totals))
                    .font(.subheadline.weight(.medium))
                    .monospacedDigit()
                    .foregroundStyle(Color.quiet)
                    .multilineTextAlignment(.trailing)
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 4)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)

            ForEach(Array(group.items.enumerated()), id: \.element.id) { index, expense in
                if index > 0 {
                    Divider().padding(.leading, 68)
                }
                ExpenseRow(expense: expense, titleIsNote: titleIsNote, onEdit: onEdit, onDelete: onDelete)
            }
        }
        .padding(.bottom, 6)
        .background(Color.panel, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

struct ExpenseRow: View {
    let expense: Expense
    let titleIsNote: Bool
    let onEdit: (Expense) -> Void
    let onDelete: (Expense) -> Void

    var body: some View {
        let look = CategoryLook(expense.category)
        let note = expense.note
        let title = titleIsNote && !note.isEmpty ? note : look.name
        let subtitle: String? = titleIsNote || note.isEmpty ? nil : note

        Button { onEdit(expense) } label: {
            HStack(spacing: 12) {
                CategoryIcon(look: look, size: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: title)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Color.primary)
                        .lineLimit(2)
                    if let subtitle {
                        Text(verbatim: subtitle)
                            .font(.subheadline)
                            .foregroundStyle(Color.quiet)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 8)
                Text(verbatim: Money.text(expense.amount, expense.currencyCode))
                    .font(.body.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(Color.primary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button("Edit", systemImage: "pencil") { onEdit(expense) }
            Button("Delete", systemImage: "trash", role: .destructive) { onDelete(expense) }
        }
        .accessibilityHint("Opens the expense for editing")
        .accessibilityAction(named: "Delete") { onDelete(expense) }
    }
}

struct AddButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "plus")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(Color.onAccent)
                .frame(width: 64, height: 64)
                .background(Color.lagoon.gradient, in: Circle())
                .shadow(color: Color.lagoon.opacity(0.35), radius: 12, y: 6)
        }
        .accessibilityLabel("Add Expense")
    }
}

struct EmptyMonthCard: View {
    let isCurrent: Bool

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "chart.pie")
                .font(.system(size: 44))
                .foregroundStyle(Color.lagoon)
                .accessibilityHidden(true)
            (isCurrent ? Text("No Expenses Yet") : Text("No Expenses in This Month"))
                .font(.title3.weight(.bold))
                .multilineTextAlignment(.center)
            Text("Tap + to add an expense. The total, chart and budget update as you go.")
                .font(.subheadline)
                .foregroundStyle(Color.quiet)
                .multilineTextAlignment(.center)
        }
        .padding(28)
        .frame(maxWidth: .infinity)
        .background(Color.panel, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}
