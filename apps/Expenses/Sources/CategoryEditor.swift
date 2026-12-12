import SwiftUI
import SwiftData

enum CategoryTarget: Identifiable {
    case new
    case edit(ExpenseCategory)

    var id: String {
        switch self {
        case .new: "new"
        case .edit(let category): category.uid.uuidString
        }
    }
}

struct CategoryEditor: View {
    let target: CategoryTarget
    let onSaved: (ExpenseCategory) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var name: String
    @State private var symbol: String
    @State private var colorIndex: Int
    @State private var confirmDelete = false

    init(target: CategoryTarget, onSaved: @escaping (ExpenseCategory) -> Void = { _ in }) {
        self.target = target
        self.onSaved = onSaved
        switch target {
        case .new:
            _name = State(initialValue: "")
            _symbol = State(initialValue: "square.grid.2x2.fill")
            _colorIndex = State(initialValue: 2)
        case .edit(let category):
            _name = State(initialValue: category.displayName)
            _symbol = State(initialValue: category.symbol)
            _colorIndex = State(initialValue: category.colorIndex)
        }
    }

    private var isNew: Bool {
        if case .new = target { true } else { false }
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 6)

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(spacing: 14) {
                        CategoryIcon(look: CategoryLook(name: trimmedName, symbol: symbol, colorIndex: colorIndex), size: 76)
                        TextField("Name", text: $name)
                            .font(.title3.weight(.semibold))
                            .multilineTextAlignment(.center)
                            .textInputAutocapitalization(.sentences)
                            .padding(.vertical, 10)
                            .background(Color.page, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }

                Section("Icon") {
                    LazyVGrid(columns: columns, spacing: 10) {
                        ForEach(SymbolCatalog.symbols, id: \.self) { item in
                            Button {
                                symbol = item
                            } label: {
                                Image(systemName: item)
                                    .font(.system(size: 18, weight: .semibold))
                                    .frame(width: 44, height: 44)
                                    .foregroundStyle(symbol == item ? Color.white : Color.primary)
                                    .background(
                                        symbol == item ? Palette.color(colorIndex) : Color.quiet.opacity(0.12),
                                        in: Circle()
                                    )
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text(SymbolCatalog.name(item)))
                            .accessibilityAddTraits(symbol == item ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, 6)
                }

                Section("Color") {
                    LazyVGrid(columns: columns, spacing: 10) {
                        ForEach(Palette.hex.indices, id: \.self) { index in
                            Button {
                                colorIndex = index
                            } label: {
                                Circle()
                                    .fill(Palette.color(index))
                                    .frame(width: 38, height: 38)
                                    .overlay {
                                        if colorIndex == index {
                                            Image(systemName: "checkmark")
                                                .font(.system(size: 15, weight: .bold))
                                                .foregroundStyle(.white)
                                        }
                                    }
                                    .padding(3)
                                    .overlay {
                                        if colorIndex == index {
                                            Circle().strokeBorder(Palette.color(index), lineWidth: 2)
                                        }
                                    }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text(Palette.name(index)))
                            .accessibilityAddTraits(colorIndex == index ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, 6)
                }

                if case .edit(let category) = target {
                    Section {
                        Button("Delete Category", role: .destructive) { confirmDelete = true }
                    } footer: {
                        let count = category.expenses.count
                        if count > 0 {
                            Text("\(count) expenses will move to No Category.")
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.page.ignoresSafeArea())
            .navigationTitle(isNew ? Text("New Category") : Text("Edit Category"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .fontWeight(.semibold)
                        .disabled(trimmedName.isEmpty)
                }
            }
            .confirmationDialog("Delete this category?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete Category", role: .destructive) { delete() }
            } message: {
                Text("Its expenses are kept and move to No Category.")
            }
        }
    }

    private func save() {
        let clean = trimmedName
        guard !clean.isEmpty else { return }
        switch target {
        case .new:
            let existing = (try? context.fetch(FetchDescriptor<ExpenseCategory>())) ?? []
            let order = (existing.map(\.sortOrder).max() ?? -1) + 1
            let category = ExpenseCategory(name: clean, symbol: symbol, colorIndex: colorIndex, sortOrder: order)
            context.insert(category)
            try? context.save()
            onSaved(category)
        case .edit(let category):
            // A built-in name left as it is stays translated.
            if let builtIn = category.builtIn, clean == String(localized: builtIn.title) {
                category.name = ""
            } else {
                category.name = clean
            }
            category.symbol = symbol
            category.colorIndex = colorIndex
            try? context.save()
            onSaved(category)
        }
        dismiss()
    }

    private func delete() {
        if case .edit(let category) = target {
            context.delete(category)
            try? context.save()
        }
        dismiss()
    }
}
