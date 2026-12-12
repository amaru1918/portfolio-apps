import SwiftData
import SwiftUI

@main
struct FlashcardsApp: App {
    private let container: ModelContainer
    private let demo: DemoScreen?
    private let demoDeck: Deck?

    init() {
        let demo = DemoScreen(arguments: ProcessInfo.processInfo.arguments)
        let schema = Schema([Deck.self, Card.self])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: demo != nil)
        let container: ModelContainer
        do {
            container = try ModelContainer(for: schema, configurations: configuration)
        } catch {
            fatalError("Unable to open the flashcards store: \(error)")
        }
        self.container = container
        self.demo = demo
        if let demo {
            demoDeck = DemoData.fill(container.mainContext, for: demo)
        } else {
            demoDeck = nil
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView(demo: demo, initialDeck: demoDeck)
                .tint(Color.ink)
                .preferredColorScheme(demo?.colorScheme)
        }
        .modelContainer(container)
    }
}
