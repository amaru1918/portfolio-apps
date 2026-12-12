import SwiftData
import SwiftUI

struct ItemEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context

    let item: ShopItem
    @State private var name: String
    @State private var quantity: String

    init(item: ShopItem) {
        self.item = item
        _name = State(initialValue: item.name)
        _quantity = State(initialValue: item.quantity)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Item") {
                    TextField("Name", text: $name)
                        .submitLabel(.done)
                        .onSubmit { save() }
                        .listRowBackground(Color.cardBackground)
                }
                Section {
                    TextField("Quantity", text: $quantity)
                        .submitLabel(.done)
                        .onSubmit { save() }
                        .listRowBackground(Color.cardBackground)
                } header: {
                    Text("Quantity")
                } footer: {
                    Text("Optional, for example 2, 500 g or 1 pack.")
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.pageBackground)
            .navigationTitle("Edit Item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(ItemText.clean(name).isEmpty)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func save() {
        guard !ItemText.clean(name).isEmpty else { return }
        ShoppingStore.update(item, name: name, quantity: quantity, in: context)
        dismiss()
    }
}
