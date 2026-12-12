import SwiftData
import SwiftUI

struct RootView: View {
    let demo: DemoScreen?
    @State private var path: [ShopList]

    init(demo: DemoScreen?, initialList: ShopList?) {
        self.demo = demo
        _path = State(initialValue: initialList.map { [$0] } ?? [])
    }

    var body: some View {
        NavigationStack(path: $path) {
            ListsView()
                .navigationDestination(for: ShopList.self) { list in
                    ListDetailView(list: list, demo: demo)
                }
        }
    }
}

struct ListsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \ShopList.sortOrder) private var lists: [ShopList]

    @State private var showCreate = false
    @State private var showRename = false
    @State private var showDelete = false
    @State private var nameDraft = ""
    @State private var selectedList: ShopList?

    var body: some View {
        ZStack {
            Color.pageBackground.ignoresSafeArea()
            if lists.isEmpty {
                ContentUnavailableView {
                    Label("No Lists Yet", systemImage: "cart")
                } description: {
                    Text("Create a list for groceries, a party or a trip to the hardware store.")
                } actions: {
                    Button("Create List") { startCreating() }
                        .buttonStyle(.borderedProminent)
                }
            } else {
                List {
                    ForEach(lists) { list in
                        NavigationLink(value: list) {
                            ListRow(list: list)
                        }
                        .listRowBackground(Color.cardBackground)
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button { startDeleting(list) } label: {
                                Label("Delete", systemImage: "trash")
                            }
                            .tint(.red)
                            Button { startRenaming(list) } label: {
                                Label("Rename", systemImage: "pencil")
                            }
                            .tint(.tangerine)
                        }
                        .contextMenu {
                            Button { startRenaming(list) } label: {
                                Label("Rename", systemImage: "pencil")
                            }
                            Button(role: .destructive) { startDeleting(list) } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }
                    .onMove { source, destination in
                        withAnimation {
                            ShoppingStore.moveLists(lists, from: source, to: destination, in: context)
                        }
                    }
                }
                .scrollContentBackground(.hidden)
            }
        }
        .navigationTitle("Shopping Lists")
        .toolbar {
            if !lists.isEmpty {
                ToolbarItem(placement: .topBarLeading) {
                    EditButton()
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button { startCreating() } label: {
                    Label("New List", systemImage: "plus")
                }
            }
        }
        .alert("New List", isPresented: $showCreate) {
            TextField("List name", text: $nameDraft)
            Button("Create") { create() }
            Button("Cancel", role: .cancel) {}
        }
        .alert("Rename List", isPresented: $showRename, presenting: selectedList) { list in
            TextField("List name", text: $nameDraft)
            Button("Save") { ShoppingStore.rename(list, to: nameDraft, in: context) }
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog("Delete this list?", isPresented: $showDelete, titleVisibility: .visible, presenting: selectedList) { list in
            Button("Delete List", role: .destructive) {
                withAnimation { ShoppingStore.deleteList(list, in: context) }
            }
        } message: { list in
            Text("“\(list.name)” and all its items will be deleted.")
        }
    }

    private func startCreating() {
        nameDraft = ""
        showCreate = true
    }

    private func startRenaming(_ list: ShopList) {
        selectedList = list
        nameDraft = list.name
        showRename = true
    }

    private func startDeleting(_ list: ShopList) {
        selectedList = list
        showDelete = true
    }

    private func create() {
        withAnimation {
            _ = ShoppingStore.createList(named: nameDraft, after: lists, in: context)
        }
    }
}

struct ListRow: View {
    let list: ShopList
    @ScaledMetric(relativeTo: .headline) private var ringSize: CGFloat = 38

    var body: some View {
        let total = list.items.count
        let inCart = list.items.filter(\.isBought).count
        let toBuy = total - inCart
        HStack(spacing: 14) {
            ProgressRing(
                progress: total == 0 ? 0 : Double(inCart) / Double(total),
                isComplete: total > 0 && toBuy == 0
            )
            .frame(width: ringSize, height: ringSize)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(list.name)
                    .font(.headline)
                Group {
                    if total == 0 {
                        Text("Empty list")
                    } else if toBuy == 0 {
                        Text("All bought")
                    } else {
                        Text("To buy: \(toBuy) · In cart: \(inCart)")
                    }
                }
                .font(.subheadline)
                .foregroundStyle(Color.softInk)
            }
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }
}

struct ProgressRing: View {
    let progress: Double
    let isComplete: Bool

    var body: some View {
        let color = isComplete ? Color.tangerine : Color.basil
        ZStack {
            Circle()
                .stroke(Color.basil.opacity(0.18), lineWidth: 5)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(color, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Image(systemName: isComplete ? "checkmark" : "cart.fill")
                .font(.caption.weight(.bold))
                .foregroundStyle(color)
        }
    }
}
