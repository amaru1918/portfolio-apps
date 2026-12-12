import SwiftData
import SwiftUI

@main
struct SubscriptionsApp: App {
    private let container: ModelContainer
    private let demo: DemoScreen?
    private let demoSubscription: Subscription?

    init() {
        let demo = DemoScreen(arguments: ProcessInfo.processInfo.arguments)
        let schema = Schema([Subscription.self])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: demo != nil)
        let container: ModelContainer
        do {
            container = try ModelContainer(for: schema, configurations: configuration)
        } catch {
            fatalError("Unable to open the subscriptions store: \(error)")
        }
        self.container = container
        self.demo = demo
        if let demo {
            demoSubscription = DemoData.fill(container.mainContext, for: demo)
        } else {
            demoSubscription = nil
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView(demo: demo, demoSubscription: demoSubscription)
                .tint(Color.tomato)
                .preferredColorScheme(demo?.colorScheme)
        }
        .modelContainer(container)
    }
}
