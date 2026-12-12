import SwiftUI
import SwiftData

struct SettingsView: View {
    let month: Date

    @Environment(\.dismiss) private var dismiss
    @Query(sort: [SortDescriptor(\ExpenseCategory.sortOrder), SortDescriptor(\ExpenseCategory.createdAt)])
    private var categories: [ExpenseCategory]
    @Query(sort: \Expense.date) private var expenses: [Expense]
    @AppStorage(Prefs.currencyKey) private var storedCurrency = ""
    @AppStorage(Prefs.budgetKey) private var budgetText = ""
    @State private var categoryTarget: CategoryTarget?

    private var currency: String { Prefs.currency(from: storedCurrency) }

    var body: some View {
        let file = Export.file(month: month, expenses: expenses)
        let bounds = MonthMath.range(of: month, calendar: .current)
        let monthCount = expenses.filter { bounds.contains($0.date) }.count

        NavigationStack {
            Form {
                Section {
                    NavigationLink {
                        CurrencyList(selection: Binding(get: { currency }, set: { storedCurrency = $0 }))
                    } label: {
                        LabeledContent("Currency") {
                            Text(verbatim: CurrencyCatalog.title(currency))
                        }
                    }
                } header: {
                    Text("Default Currency")
                } footer: {
                    Text("New expenses start in this currency. The month total, chart and budget count expenses in it.")
                }

                Section {
                    HStack {
                        TextField("No budget", text: $budgetText)
                            .keyboardType(.decimalPad)
                            .monospacedDigit()
                            .accessibilityLabel("Monthly Budget")
                        Text(verbatim: currency)
                            .foregroundStyle(Color.quiet)
                            .accessibilityHidden(true)
                    }
                } header: {
                    Text("Monthly Budget")
                } footer: {
                    budgetFooter
                }

                Section {
                    ForEach(categories) { category in
                        Button {
                            categoryTarget = .edit(category)
                        } label: {
                            HStack(spacing: 12) {
                                CategoryIcon(look: CategoryLook(category), size: 32)
                                Text(verbatim: category.displayName)
                                    .foregroundStyle(Color.primary)
                                Spacer(minLength: 8)
                                Text(verbatim: category.expenses.count.formatted())
                                    .monospacedDigit()
                                    .foregroundStyle(Color.quiet)
                                Image(systemName: "chevron.right")
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(.tertiary)
                                    .accessibilityHidden(true)
                            }
                        }
                        .accessibilityHint("Edit Category")
                    }
                    Button {
                        categoryTarget = .new
                    } label: {
                        Label("Add Category", systemImage: "plus.circle.fill")
                    }
                } header: {
                    Text("Categories")
                } footer: {
                    Text("The number shows how many expenses use the category.")
                }

                Section {
                    ShareLink(item: file, preview: SharePreview(file.fileName, image: Image(systemName: "tablecells"))) {
                        Label("Export \(DayText.month(month)) as CSV", systemImage: "tablecells")
                    }
                    .disabled(monthCount == 0)
                } header: {
                    Text("Export")
                } footer: {
                    Text("The file opens in Numbers, Excel and Google Sheets. Your expenses stay on this iPhone.")
                }
            }
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .background(Color.page.ignoresSafeArea())
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
            .sheet(item: $categoryTarget) { target in
                CategoryEditor(target: target)
            }
        }
    }

    @ViewBuilder
    private var budgetFooter: some View {
        let trimmed = budgetText.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            Text("Leave empty to turn the budget off.")
        } else if let value = AmountInput.parse(trimmed), value > 0 {
            Text("Shown on the month screen with what is left to spend.")
        } else {
            Text("Enter a number, for example 1500.")
                .foregroundStyle(Color.danger)
        }
    }
}

struct CurrencyList: View {
    @Binding var selection: String
    @State private var query = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let codes = CurrencyCatalog.codes(including: selection).filter(matches)
        List(codes, id: \.self) { code in
            Button {
                selection = code
                dismiss()
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: CurrencyCatalog.name(code))
                            .foregroundStyle(Color.primary)
                        Text(verbatim: code)
                            .font(.caption)
                            .foregroundStyle(Color.quiet)
                    }
                    Spacer()
                    if code == selection {
                        Image(systemName: "checkmark")
                            .fontWeight(.semibold)
                            .foregroundStyle(Color.lagoon)
                    }
                }
            }
            .accessibilityAddTraits(code == selection ? .isSelected : [])
        }
        .searchable(text: $query)
        .navigationTitle("Currency")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func matches(_ code: String) -> Bool {
        let text = query.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return true }
        return code.localizedCaseInsensitiveContains(text)
            || CurrencyCatalog.name(code).localizedCaseInsensitiveContains(text)
    }
}
