import SwiftData
import SwiftUI

struct ListDetailView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Query private var frequent: [FrequentItem]

    let list: ShopList
    let demo: DemoScreen?

    @State private var newName: String
    @State private var newQuantity = ""
    @FocusState private var focusedField: Field?
    @State private var editingItem: ShopItem?
    @State private var showRename = false
    @State private var renameDraft = ""
    @State private var confirmDeleteBought = false
    @ScaledMetric(relativeTo: .body) private var quantityWidth: CGFloat = 64

    private enum Field: Hashable {
        case name
        case quantity
    }

    init(list: ShopList, demo: DemoScreen?) {
        self.list = list
        self.demo = demo
        _newName = State(initialValue: demo == .suggestions ? DemoData.typedPrefix : "")
    }

    var body: some View {
        let toBuy = list.itemsToBuy
        let inCart = list.itemsInCart
        List {
            if !list.items.isEmpty {
                Section {
                    if toBuy.isEmpty {
                        Label("Everything is in the cart", systemImage: "checkmark.seal.fill")
                            .foregroundStyle(Color.basil)
                            .listRowBackground(Color.cardBackground)
                    } else {
                        ForEach(toBuy) { item in
                            itemRow(item)
                        }
                    }
                } header: {
                    SectionHeader(title: "To Buy", count: toBuy.count, color: .basil)
                }
            }
            if !inCart.isEmpty {
                Section {
                    ForEach(inCart) { item in
                        itemRow(item)
                    }
                    cartActions
                } header: {
                    SectionHeader(title: "In Cart", count: inCart.count, color: .tangerine)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .background(Color.pageBackground)
        .overlay {
            if list.items.isEmpty {
                ContentUnavailableView {
                    Label("This List Is Empty", systemImage: "basket")
                } description: {
                    Text("Type an item below. Items you add often will show up as suggestions.")
                }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            addBar
        }
        .navigationTitle(list.name)
        .toolbar {
            toolbarContent(cartIsEmpty: inCart.isEmpty)
        }
        .sheet(item: $editingItem) { item in
            ItemEditor(item: item)
        }
        .alert("Rename List", isPresented: $showRename) {
            TextField("List name", text: $renameDraft)
            Button("Save") { ShoppingStore.rename(list, to: renameDraft, in: context) }
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog("Delete bought items?", isPresented: $confirmDeleteBought, titleVisibility: .visible) {
            Button("Delete Bought", role: .destructive) {
                withAnimation { ShoppingStore.deleteBought(in: list, context: context) }
            }
        } message: {
            Text("Items in the cart will be removed from this list.")
        }
        .sensoryFeedback(.selection, trigger: inCart.count)
        .task {
            await openDemoEditor()
        }
    }

    // MARK: - Rows

    private func itemRow(_ item: ShopItem) -> some View {
        ItemRow(item: item) {
            withAnimation(.snappy) { ShoppingStore.toggle(item, in: context) }
        }
        .listRowBackground(Color.cardBackground)
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(role: .destructive) {
                withAnimation { ShoppingStore.delete(item, in: context) }
            } label: {
                Label("Delete", systemImage: "trash")
            }
            Button { editingItem = item } label: {
                Label("Edit", systemImage: "pencil")
            }
            .tint(.tangerine)
        }
    }

    private var cartActions: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 10))
            : AnyLayout(HStackLayout(spacing: 12))
        return layout {
            Button { uncheckAll() } label: {
                Label("Uncheck All", systemImage: "arrow.uturn.backward")
                    .frame(maxWidth: .infinity)
            }
            .tint(.basil)
            Button(role: .destructive) { confirmDeleteBought = true } label: {
                Label("Delete Bought", systemImage: "trash")
                    .frame(maxWidth: .infinity)
            }
        }
        .buttonStyle(.bordered)
        .font(.subheadline.weight(.semibold))
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
        .listRowInsets(EdgeInsets(top: 10, leading: 0, bottom: 4, trailing: 0))
    }

    @ToolbarContentBuilder
    private func toolbarContent(cartIsEmpty: Bool) -> some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            ShareLink(item: shareText, subject: Text(list.name)) {
                Label("Share", systemImage: "square.and.arrow.up")
            }
            .disabled(list.items.isEmpty)
        }
        ToolbarItem(placement: .topBarTrailing) {
            Menu {
                Button {
                    renameDraft = list.name
                    showRename = true
                } label: {
                    Label("Rename List", systemImage: "pencil")
                }
                Button { uncheckAll() } label: {
                    Label("Uncheck All", systemImage: "arrow.uturn.backward")
                }
                .disabled(cartIsEmpty)
                Button(role: .destructive) { confirmDeleteBought = true } label: {
                    Label("Delete Bought", systemImage: "trash")
                }
                .disabled(cartIsEmpty)
            } label: {
                Label("More", systemImage: "ellipsis.circle")
            }
        }
    }

    // MARK: - Add bar

    private var addBar: some View {
        VStack(spacing: 10) {
            if showsSuggestions, !suggestions.isEmpty {
                suggestionChips
            }
            HStack(spacing: 8) {
                TextField("Add item", text: $newName)
                    .focused($focusedField, equals: .name)
                    .submitLabel(.done)
                    .onSubmit { addTypedItem() }
                    .accessibilityLabel(Text("Item name"))
                Divider()
                    .frame(height: 24)
                TextField("Qty", text: $newQuantity)
                    .focused($focusedField, equals: .quantity)
                    .multilineTextAlignment(.center)
                    .lineLimit(1)
                    .frame(width: quantityWidth)
                    .submitLabel(.done)
                    .onSubmit { addTypedItem() }
                    .accessibilityLabel(Text("Quantity, optional"))
                Button { addTypedItem() } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title)
                }
                .disabled(!canAdd)
                .accessibilityLabel(Text("Add Item"))
            }
            .padding(.leading, 16)
            .padding(.trailing, 8)
            .padding(.vertical, 6)
            .background(Color.cardBackground, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(Color.basil.opacity(focusedField == nil ? 0.25 : 0.7), lineWidth: 1.5)
            }
            .padding(.horizontal, 12)
        }
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background(.bar)
    }

    private var suggestionChips: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(suggestions, id: \.self) { name in
                    Button { addSuggested(name) } label: {
                        Label(name, systemImage: "plus")
                            .font(.subheadline.weight(.medium))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Color.basil.opacity(0.14), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Color.basil)
                    .accessibilityLabel(Text("Add \(name)"))
                    .contextMenu {
                        Button(role: .destructive) {
                            ShoppingStore.forgetSuggestion(named: name, in: context)
                        } label: {
                            Label("Remove Suggestion", systemImage: "xmark.circle")
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
        }
        .scrollIndicators(.hidden)
    }

    private var showsSuggestions: Bool {
        focusedField != nil || !newName.isEmpty
    }

    private var suggestions: [String] {
        Suggestions.make(
            query: newName,
            from: frequent.map {
                SuggestionCandidate(name: $0.name, timesAdded: $0.timesAdded, lastAdded: $0.lastAdded)
            },
            excluding: list.items.filter { !$0.isBought }.map(\.name),
            limit: 12
        )
    }

    private var canAdd: Bool {
        !ItemText.clean(newName).isEmpty
    }

    private var shareText: String {
        ShareText.make(
            title: list.name,
            toBuy: list.itemsToBuy.map { ShareLine(name: $0.name, quantity: $0.quantity) },
            inCart: list.itemsInCart.map { ShareLine(name: $0.name, quantity: $0.quantity) },
            inCartHeading: String(localized: "In cart:")
        )
    }

    // MARK: - Actions

    private func addTypedItem() {
        guard canAdd else { return }
        withAnimation {
            _ = ShoppingStore.addItem(named: newName, quantity: newQuantity, to: list, in: context)
        }
        newName = ""
        newQuantity = ""
        focusedField = .name
    }

    private func addSuggested(_ name: String) {
        withAnimation {
            _ = ShoppingStore.addItem(named: name, quantity: newQuantity, to: list, in: context)
        }
        newName = ""
        newQuantity = ""
    }

    private func uncheckAll() {
        withAnimation { ShoppingStore.uncheckAll(in: list, context: context) }
    }

    private func openDemoEditor() async {
        guard demo == .editItem else { return }
        try? await Task.sleep(for: .milliseconds(700))
        editingItem = list.items.first { $0.name == DemoData.editedItemName }
    }
}

struct ItemRow: View {
    let item: ShopItem
    let onToggle: () -> Void

    var body: some View {
        Button { onToggle() } label: {
            HStack(spacing: 12) {
                Image(systemName: item.isBought ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(item.isBought ? Color.tangerine : Color.basil)
                    .contentTransition(.symbolEffect(.replace))
                Text(item.name)
                    .strikethrough(item.isBought)
                    .foregroundStyle(item.isBought ? Color.secondary : Color.primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if !item.quantity.isEmpty {
                    Text(item.quantity)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(item.isBought ? Color.secondary : Color.basil)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 3)
                        .background((item.isBought ? Color.secondary : Color.basil).opacity(0.13), in: Capsule())
                }
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: accessibilityName))
        .accessibilityValue(item.isBought ? Text("In cart") : Text("Not bought"))
        .accessibilityHint(item.isBought ? Text("Moves the item back to the list.") : Text("Puts the item in the cart."))
    }

    private var accessibilityName: String {
        item.quantity.isEmpty ? item.name : "\(item.name), \(item.quantity)"
    }
}
