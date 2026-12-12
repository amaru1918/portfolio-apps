import SwiftUI
import SwiftData

@main
struct ExpensesApp: App {
    private let container: ModelContainer
    private let demo = DemoScreen.current

    init() {
        let schema = Schema([Expense.self, ExpenseCategory.self])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: DemoScreen.isActive)
        do {
            container = try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            fatalError("Could not open the expenses store: \(error)")
        }
        if DemoScreen.isActive {
            DemoData.fill(container.mainContext)
        } else {
            CategorySeed.seedIfNeeded(container.mainContext)
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView(demo: demo)
                .tint(Color.lagoon)
                .fontDesign(.rounded)
                .preferredColorScheme(demo?.colorScheme)
        }
        .modelContainer(container)
    }
}
