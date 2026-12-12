import SwiftUI
import Charts

struct TrendPoint: Identifiable {
    let month: Date
    let amount: Decimal
    let isSelected: Bool

    var id: Date { month }
    var value: Double { amount.doubleValue }
}

struct CategoryDetailView: View {
    let route: CategoryRoute
    let expenses: [Expense]
    let categories: [ExpenseCategory]
    let currency: String
    let onEdit: (Expense) -> Void
    let onDelete: (Expense) -> Void

    @State private var editing: ExpenseCategory?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let calendar = Calendar.current
        let mainCode = currency.uppercased()
        let category = route.categoryID.flatMap { id in categories.first { $0.uid == id } }
        let look = CategoryLook(category)
        let inCategory = expenses.filter { $0.category?.uid == route.categoryID }
        let bounds = MonthMath.range(of: route.month, calendar: calendar)
        let monthItems = inCategory.filter { bounds.contains($0.date) }
        let spent = Totals.sum(monthItems.map(\.money), in: mainCode)
        let others = Totals.byCurrency(monthItems.map(\.money), main: mainCode).filter { $0.code != mainCode }
        let monthTotal = Totals.sum(expenses.filter { bounds.contains($0.date) }.map(\.money), in: mainCode)
        let share = monthTotal > 0 ? spent.doubleValue / monthTotal.doubleValue : 0
        let points = MonthMath.months(6, endingAt: route.month, calendar: calendar).map { month in
            let range = MonthMath.range(of: month, calendar: calendar)
            return TrendPoint(
                month: month,
                amount: Totals.sum(inCategory.filter { range.contains($0.date) }.map(\.money), in: mainCode),
                isSelected: month == bounds.lowerBound
            )
        }
        let days = Days.groups(monthItems, date: \.date, calendar: calendar)

        ScrollView {
            VStack(spacing: 16) {
                VStack(spacing: 10) {
                    CategoryIcon(look: look, size: 76)
                    Text(verbatim: look.name)
                        .font(.title2.weight(.bold))
                        .multilineTextAlignment(.center)
                    Text(verbatim: DayText.month(route.month))
                        .font(.subheadline)
                        .foregroundStyle(Color.quiet)
                }
                .padding(.top, 6)
                .accessibilityElement(children: .combine)

                stats(spent: spent, others: others, share: share, count: monthItems.count)

                TrendCard(points: points, color: look.color, currency: currency)

                if days.isEmpty {
                    Text("No expenses in this category this month.")
                        .font(.subheadline)
                        .foregroundStyle(Color.quiet)
                        .multilineTextAlignment(.center)
                        .padding(24)
                        .frame(maxWidth: .infinity)
                        .background(Color.panel, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                } else {
                    ForEach(days, id: \.day) { group in
                        DayCard(group: group, currency: currency, titleIsNote: true, onEdit: onEdit, onDelete: onDelete)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .background(Color.page.ignoresSafeArea())
        .navigationTitle(Text(verbatim: look.name))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let category {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Edit") { editing = category }
                        .accessibilityLabel("Edit Category")
                }
            }
        }
        .sheet(item: $editing) { category in
            CategoryEditor(target: .edit(category))
        }
    }

    private func stats(spent: Decimal, others: [CurrencyAmount], share: Double, count: Int) -> some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 10))
            : AnyLayout(HStackLayout(spacing: 10))
        return VStack(alignment: .leading, spacing: 8) {
            layout {
                StatTile(title: "Spent", value: Money.text(spent, currency))
                StatTile(title: "Share", value: Money.percent(Int((share * 100).rounded())))
                StatTile(title: "Expenses", value: count.formatted())
            }
            if !others.isEmpty {
                Text(verbatim: "+ " + Money.list(others))
                    .font(.footnote)
                    .monospacedDigit()
                    .foregroundStyle(Color.quiet)
                    .padding(.horizontal, 4)
            }
        }
    }
}

struct StatTile: View {
    let title: LocalizedStringKey
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.quiet)
            Text(verbatim: value)
                .font(.headline)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color.panel, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

struct TrendCard: View {
    let points: [TrendPoint]
    let color: Color
    let currency: String

    var body: some View {
        let used = points.filter { $0.amount > 0 }
        let average = used.isEmpty ? Decimal(0) : used.reduce(Decimal(0)) { $0 + $1.amount } / Decimal(used.count)
        let top = max(points.map(\.value).max() ?? 0, 1)

        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("Last 6 Months")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                if !used.isEmpty {
                    Text("Average \(Money.short(average, currency))")
                        .font(.subheadline)
                        .monospacedDigit()
                        .foregroundStyle(Color.quiet)
                }
            }
            Chart(points) { point in
                BarMark(
                    x: .value("Month", point.month, unit: .month),
                    y: .value("Amount", point.value)
                )
                .cornerRadius(6)
                .foregroundStyle(point.isSelected ? color : color.opacity(0.32))
                .annotation(position: .top, spacing: 4) {
                    if point.amount > 0 {
                        Text(verbatim: Money.short(point.amount, currency))
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(point.isSelected ? Color.primary : Color.quiet)
                    }
                }
                .accessibilityLabel(Text(verbatim: DayText.month(point.month)))
                .accessibilityValue(Text(verbatim: Money.text(point.amount, currency)))
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .month)) { _ in
                    AxisValueLabel(format: .dateTime.month(.abbreviated), centered: true)
                }
            }
            .chartYAxis(.hidden)
            .chartYScale(domain: 0...(top * 1.2))
            .frame(height: 180)
        }
        .padding(18)
        .background(Color.panel, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}
