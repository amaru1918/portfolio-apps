import SwiftUI
import SwiftData

struct ExpenseEditor: View {
    let target: ExpenseTarget
    let onSaved: (Date) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: [SortDescriptor(\ExpenseCategory.sortOrder), SortDescriptor(\ExpenseCategory.createdAt)])
    private var categories: [ExpenseCategory]

    @State private var amountText: String
    @State private var currency: String
    @State private var date: Date
    @State private var note: String
    @State private var categoryID: UUID?
    @State private var didSetUp = false
    @State private var showNewCategory = false
    @State private var confirmDelete = false
    @FocusState private var amountFocused: Bool
    @ScaledMetric(relativeTo: .largeTitle) private var amountSize: CGFloat = 52

    init(target: ExpenseTarget, defaultCurrency: String, onSaved: @escaping (Date) -> Void) {
        self.target = target
        self.onSaved = onSaved
        switch target {
        case .new(let date):
            _amountText = State(initialValue: "")
            _currency = State(initialValue: defaultCurrency)
            _date = State(initialValue: date)
            _note = State(initialValue: "")
            _categoryID = State(initialValue: nil)
        case .edit(let expense):
            _amountText = State(initialValue: AmountInput.text(for: expense.amount))
            _currency = State(initialValue: expense.currencyCode)
            _date = State(initialValue: expense.date)
            _note = State(initialValue: expense.note)
            _categoryID = State(initialValue: expense.category?.uid)
        }
    }

    private var isEditing: Bool {
        if case .edit = target { true } else { false }
    }

    private var amount: Decimal? {
        guard let value = AmountInput.parse(amountText), value > 0 else { return nil }
        return value
    }

    private var calendar: Calendar { .current }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    amountCard
                    categoryCard
                    detailsCard
                    if isEditing {
                        deleteButton
                    }
                }
                .padding(16)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color.page.ignoresSafeArea())
            .navigationTitle(isEditing ? Text("Edit Expense") : Text("New Expense"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .fontWeight(.semibold)
                        .disabled(amount == nil)
                }
            }
            .sheet(isPresented: $showNewCategory) {
                CategoryEditor(target: .new) { categoryID = $0.uid }
            }
            .confirmationDialog("Delete this expense?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) { delete() }
            } message: {
                Text("This can't be undone.")
            }
            .onAppear(perform: setUp)
        }
    }

    // MARK: Parts

    private var amountCard: some View {
        VStack(spacing: 12) {
            Text("Amount")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.quiet)
                .accessibilityHidden(true)
            TextField(text: $amountText, prompt: Text(verbatim: "0")) {
                Text("Amount")
            }
            .font(.system(size: amountSize, weight: .bold, design: .rounded))
            .monospacedDigit()
            .multilineTextAlignment(.center)
            .keyboardType(.decimalPad)
            .focused($amountFocused)
            .minimumScaleFactor(0.5)
            currencyMenu
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22)
        .padding(.horizontal, 16)
        .background(Color.panel, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
    }

    private var currencyMenu: some View {
        Menu {
            ForEach(CurrencyCatalog.codes(including: currency), id: \.self) { code in
                Button {
                    currency = code
                } label: {
                    if code == currency {
                        Label(CurrencyCatalog.title(code), systemImage: "checkmark")
                    } else {
                        Text(verbatim: CurrencyCatalog.title(code))
                    }
                }
            }
        } label: {
            HStack(spacing: 6) {
                Text(verbatim: currency)
                    .font(.headline)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption.weight(.bold))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .foregroundStyle(Color.lagoon)
            .background(Color.lagoon.opacity(0.12), in: Capsule())
        }
        .accessibilityLabel("Currency")
        .accessibilityValue(Text(verbatim: CurrencyCatalog.title(currency)))
    }

    private var categoryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Category")
                .font(.headline)
                .padding(.leading, 4)
                .accessibilityAddTraits(.isHeader)
            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 6, alignment: .top), count: 4),
                spacing: 16
            ) {
                ForEach(categories) { category in
                    CategoryTile(look: CategoryLook(category), isSelected: categoryID == category.uid) {
                        categoryID = category.uid
                    }
                }
                NewCategoryTile { showNewCategory = true }
            }
            .padding(.vertical, 16)
            .padding(.horizontal, 8)
            .background(Color.panel, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        }
    }

    private var detailsCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                DayChip(title: "Today", isOn: calendar.isDateInToday(date)) { setDay(0) }
                DayChip(title: "Yesterday", isOn: calendar.isDateInYesterday(date)) { setDay(-1) }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 4)

            DatePicker("Date", selection: $date, displayedComponents: .date)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)

            Divider().padding(.leading, 16)

            TextField("Note (optional)", text: $note, axis: .vertical)
                .lineLimit(1...4)
                .padding(16)
        }
        .background(Color.panel, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
    }

    private var deleteButton: some View {
        Button(role: .destructive) {
            confirmDelete = true
        } label: {
            Label("Delete Expense", systemImage: "trash")
                .font(.body.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .foregroundStyle(Color.danger)
                .background(Color.danger.opacity(0.12), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    // MARK: Actions

    private func setUp() {
        guard !didSetUp else { return }
        didSetUp = true
        guard !isEditing else { return }
        if categoryID == nil {
            // Start with the category of the last added expense.
            var descriptor = FetchDescriptor<Expense>(sortBy: [SortDescriptor(\.createdAt, order: .reverse)])
            descriptor.fetchLimit = 1
            let last = (try? context.fetch(descriptor))?.first
            categoryID = last?.category?.uid ?? categories.first?.uid
        }
        if !DemoScreen.isActive {
            Task {
                try? await Task.sleep(for: .milliseconds(350))
                amountFocused = true
            }
        }
    }

    private func setDay(_ offset: Int) {
        let now = Date.now
        guard let day = calendar.date(byAdding: .day, value: offset, to: now) else { return }
        date = offset == 0 ? now : (calendar.date(bySettingHour: 12, minute: 0, second: 0, of: day) ?? day)
    }

    private func save() {
        guard let amount else { return }
        let category = categories.first { $0.uid == categoryID }
        let cleanNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        switch target {
        case .new:
            let expense = Expense(amount: amount, currencyCode: currency, date: date, note: cleanNote)
            context.insert(expense)
            expense.category = category
        case .edit(let expense):
            expense.amount = amount
            expense.currencyCode = currency
            expense.date = date
            expense.note = cleanNote
            expense.category = category
        }
        try? context.save()
        onSaved(date)
        dismiss()
    }

    private func delete() {
        if case .edit(let expense) = target {
            context.delete(expense)
            try? context.save()
        }
        dismiss()
    }
}

struct DayChip: View {
    let title: LocalizedStringKey
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .foregroundStyle(isOn ? Color.onAccent : Color.lagoon)
                .background(isOn ? Color.lagoon : Color.lagoon.opacity(0.12), in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

struct CategoryTile: View {
    let look: CategoryLook
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                ZStack {
                    Circle()
                        .strokeBorder(isSelected ? look.color : Color.clear, lineWidth: 3)
                        .frame(width: 62, height: 62)
                    CategoryIcon(look: look, size: 50)
                }
                Text(verbatim: look.name)
                    .font(.caption.weight(isSelected ? .bold : .medium))
                    .foregroundStyle(isSelected ? Color.primary : Color.quiet)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: look.name))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}

struct NewCategoryTile: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: "plus")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Color.lagoon)
                    .frame(width: 50, height: 50)
                    .overlay(Circle().strokeBorder(Color.lagoon, style: StrokeStyle(lineWidth: 2, dash: [5, 4])))
                    .frame(width: 62, height: 62)
                Text("New")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Color.lagoon)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("New Category")
        .accessibilityAddTraits(.isButton)
    }
}
