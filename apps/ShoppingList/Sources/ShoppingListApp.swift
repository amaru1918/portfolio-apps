import SwiftData
import SwiftUI

@main
struct ShoppingListApp: App {
    private let container: ModelContainer
    private let demo: DemoScreen?
    private let demoList: ShopList?

    init() {
        let demo = DemoScreen(arguments: ProcessInfo.processInfo.arguments)
        let schema = Schema([ShopList.self, ShopItem.self, FrequentItem.self])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: demo != nil)
        let container: ModelContainer
        do {
            container = try ModelContainer(for: schema, configurations: configuration)
        } catch {
            fatalError("Unable to open the shopping list store: \(error)")
        }
        self.container = container
        self.demo = demo
        if let demo {
            demoList = DemoData.fill(container.mainContext, for: demo)
        } else {
            demoList = nil
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView(demo: demo, initialList: demoList)
                .fontDesign(.rounded)
                .tint(.basil)
                .preferredColorScheme(demo?.colorScheme)
        }
        .modelContainer(container)
    }
}
