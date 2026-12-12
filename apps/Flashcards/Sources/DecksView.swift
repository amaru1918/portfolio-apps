import SwiftData
import SwiftUI

struct RootView: View {
    let demo: DemoScreen?
    @State private var path: [Deck]

    init(demo: DemoScreen?, initialDeck: Deck?) {
        self.demo = demo
        _path = State(initialValue: initialDeck.map { [$0] } ?? [])
    }

    var body: some View {
        NavigationStack(path: $path) {
            DecksView()
                .navigationDestination(for: Deck.self) { deck in
                    DeckDetailView(deck: deck, demo: demo)
                }
        }
    }
}

enum DeckEditorTarget: Identifiable {
    case new
    case edit(Deck)

    var id: String {
        switch self {
        case .new: "new"
        case .edit(let deck): "edit-\(deck.persistentModelID.hashValue)"
        }
    }
}

struct DecksView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Deck.createdAt) private var decks: [Deck]
    @State private var editorTarget: DeckEditorTarget?
    @State private var deckToDelete: Deck?

    var body: some View {
        List {
            if !decks.isEmpty {
                Section {
                    ForEach(decks) { deck in
                        NavigationLink(value: deck) {
                            DeckRow(deck: deck)
                        }
                        .listRowBackground(Color.cardBackground)
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                deckToDelete = deck
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                            Button {
                                editorTarget = .edit(deck)
                            } label: {
                                Label("Edit", systemImage: "pencil")
                            }
                            .tint(Color.ink)
                        }
                        .contextMenu {
                            Button {
                                editorTarget = .edit(deck)
                            } label: {
                                Label("Edit Deck", systemImage: "pencil")
                            }
                            Button(role: .destructive) {
                                deckToDelete = deck
                            } label: {
                                Label("Delete Deck", systemImage: "trash")
                            }
                        }
                    }
                } footer: {
                    Text("Swipe a deck to edit or delete it.")
                }
            }
        }
        .listRowSpacing(10)
        .scrollContentBackground(.hidden)
        .background(Color.pageBackground)
        .overlay {
            if decks.isEmpty {
                ContentUnavailableView {
                    Label("No Decks Yet", systemImage: "rectangle.on.rectangle.angled")
                } description: {
                    Text("Create a deck for the language you are learning, then add words or paste a whole list.")
                } actions: {
                    Button("New Deck") {
                        editorTarget = .new
                    }
                    .foregroundStyle(Color.onAccent)
                    .buttonStyle(.borderedProminent)
                }
            }
        }
        .navigationTitle("Decks")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    editorTarget = .new
                } label: {
                    Label("New Deck", systemImage: "plus")
                }
            }
        }
        .sheet(item: $editorTarget) { target in
            DeckEditor(target: target)
        }
        .confirmationDialog(
            "Delete this deck?",
            isPresented: Binding(
                get: { deckToDelete != nil },
                set: { if !$0 { deckToDelete = nil } }
            ),
            titleVisibility: .visible,
            presenting: deckToDelete
        ) { deck in
            Button("Delete Deck", role: .destructive) {
                context.delete(deck)
                try? context.save()
            }
        } message: { deck in
            Text("“\(deck.name)” and all its cards will be deleted.")
        }
    }
}

struct DeckRow: View {
    let deck: Deck

    var body: some View {
        let progress = deck.progress(now: .now)
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 10) {
                LanguageBadge(code: deck.languageCode)
                VStack(alignment: .leading, spacing: 2) {
                    Text(deck.name)
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text(LanguageCatalog.name(for: deck.languageCode))
                        .font(.subheadline)
                        .foregroundStyle(Color.softInk)
                }
                Spacer(minLength: 8)
                if progress.due > 0 {
                    DueBadge(count: progress.due)
                }
            }
            BoxBar(counts: progress.boxCounts)
            HStack {
                Text("\(progress.total) cards")
                Spacer()
                Text("Learned: \(progress.learned)")
            }
            .font(.footnote)
            .foregroundStyle(Color.softInk)
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }
}

struct DeckEditor: View {
    let target: DeckEditorTarget
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var languageCode: String
    private let languages: [LanguageOption]

    init(target: DeckEditorTarget) {
        self.target = target
        let name: String
        let code: String
        switch target {
        case .new:
            name = ""
            code = LanguageCatalog.defaultCode
        case .edit(let deck):
            name = deck.name
            code = deck.languageCode
        }
        _name = State(initialValue: name)
        _languageCode = State(initialValue: code)
        languages = LanguageCatalog.options(including: code)
    }

    private var isNew: Bool {
        if case .new = target { return true }
        return false
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Deck name", text: $name)
                        .textInputAutocapitalization(.words)
                } footer: {
                    Text("For example: Spanish Basics or Verbs for the exam.")
                }
                Section {
                    Picker("Language of the words", selection: $languageCode) {
                        ForEach(languages) { language in
                            Text(language.name).tag(language.code)
                        }
                    }
                    .pickerStyle(.navigationLink)
                } footer: {
                    Text("Words are pronounced with a voice of this language. Voices are built into iOS and work offline.")
                }
            }
            .navigationTitle(isNew ? Text("New Deck") : Text("Edit Deck"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(TextKey.clean(name).isEmpty)
                }
            }
        }
    }

    private func save() {
        let cleanName = TextKey.clean(name)
        guard !cleanName.isEmpty else { return }
        switch target {
        case .new:
            context.insert(Deck(name: cleanName, languageCode: languageCode))
        case .edit(let deck):
            deck.name = cleanName
            deck.languageCode = languageCode
        }
        try? context.save()
        dismiss()
    }
}
