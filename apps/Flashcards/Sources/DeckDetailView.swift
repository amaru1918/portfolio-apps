import SwiftData
import SwiftUI

enum CardEditorTarget: Identifiable {
    case new
    case edit(Card)

    var id: String {
        switch self {
        case .new: "new"
        case .edit(let card): "edit-\(card.persistentModelID.hashValue)"
        }
    }
}

struct DeckDetailView: View {
    let deck: Deck
    let demo: DemoScreen?
    @Environment(\.modelContext) private var context
    @State private var showStudy = false
    @State private var showImport = false
    @State private var showDeckEditor = false
    @State private var cardEditor: CardEditorTarget?
    @State private var didRunDemo = false

    var body: some View {
        Group {
            if deck.cards.isEmpty {
                ContentUnavailableView {
                    Label("No Cards Yet", systemImage: "rectangle.stack.badge.plus")
                } description: {
                    Text("Add words one by one or paste a whole list in the format “word — translation”.")
                } actions: {
                    Button("Add Card") { cardEditor = .new }
                        .foregroundStyle(Color.onAccent)
                        .buttonStyle(.borderedProminent)
                    Button("Import Words") { showImport = true }
                }
            } else {
                cardList
            }
        }
        .background(Color.pageBackground)
        .navigationTitle(deck.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Menu {
                    Button {
                        showImport = true
                    } label: {
                        Label("Import Words", systemImage: "square.and.arrow.down")
                    }
                    Button {
                        showDeckEditor = true
                    } label: {
                        Label("Edit Deck", systemImage: "pencil")
                    }
                } label: {
                    Label("More", systemImage: "ellipsis.circle")
                }
                Button {
                    cardEditor = .new
                } label: {
                    Label("Add Card", systemImage: "plus")
                }
            }
        }
        .fullScreenCover(isPresented: $showStudy) {
            StudyView(
                deck: deck,
                startIndex: demo?.studyStartIndex ?? 0,
                startFlipped: demo == .studyBack
            )
        }
        .sheet(isPresented: $showImport) {
            ImportView(deck: deck, initialText: demo == .importWords ? DemoData.importText : "")
        }
        .sheet(isPresented: $showDeckEditor) {
            DeckEditor(target: .edit(deck))
        }
        .sheet(item: $cardEditor) { target in
            CardEditor(target: target, deck: deck)
        }
        .task {
            guard let demo, !didRunDemo else { return }
            didRunDemo = true
            try? await Task.sleep(for: .milliseconds(500))
            switch demo {
            case .studyFront, .studyBack:
                showStudy = true
            case .importWords:
                showImport = true
            case .decks, .deck:
                break
            }
        }
    }

    private var cardList: some View {
        let now = Date.now
        let progress = deck.progress(now: now)
        return List {
            Section {
                ProgressPanel(progress: progress)
                    .listRowBackground(Color.cardBackground)
            } footer: {
                Text("A card you know moves up one box, a card you forget goes back to box 1. Boxes 1–5 come back after 1, 2, 4, 8 and 16 days.")
            }
            Section {
                ForEach(deck.sortedCards) { card in
                    Button {
                        cardEditor = .edit(card)
                    } label: {
                        CardRow(card: card, isDue: Leitner.isDue(card.due, now: now))
                    }
                    .listRowBackground(Color.cardBackground)
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) {
                            context.delete(card)
                            try? context.save()
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
                }
            } header: {
                Text("Cards")
            }
        }
        .scrollContentBackground(.hidden)
        .safeAreaInset(edge: .bottom) {
            StudyBar(progress: progress) {
                showStudy = true
            }
        }
    }
}

struct ProgressPanel: View {
    let progress: DeckProgress

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 16) {
                MasteryRing(value: progress.mastery)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Progress")
                        .font(.headline)
                    Text("\(progress.learned) of \(progress.total) learned")
                        .font(.subheadline)
                        .foregroundStyle(Color.softInk)
                    Text("Due today: \(progress.due)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(progress.due > 0 ? Color.marigold : Color.softInk)
                }
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)
            BoxBar(counts: progress.boxCounts, height: 12)
            HStack(spacing: 6) {
                ForEach(1...Leitner.boxCount, id: \.self) { box in
                    VStack(spacing: 2) {
                        Text(progress.boxCounts[box - 1], format: .number)
                            .font(.headline)
                            .monospacedDigit()
                            .foregroundStyle(Color.box(box))
                        Text("Box \(box)")
                            .font(.caption2)
                            .foregroundStyle(Color.softInk)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .padding(.vertical, 8)
    }
}

struct MasteryRing: View {
    let value: Double

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.ink.opacity(0.15), lineWidth: 8)
            Circle()
                .trim(from: 0, to: max(0, min(value, 1)))
                .stroke(Color.ink, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text(value, format: .percent.precision(.fractionLength(0)))
                .font(.callout.weight(.bold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(10)
        }
        .frame(width: 68, height: 68)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Mastery"))
        .accessibilityValue(Text(value, format: .percent.precision(.fractionLength(0))))
    }
}

struct StudyBar: View {
    let progress: DeckProgress
    let start: () -> Void

    var body: some View {
        VStack(spacing: 6) {
            Button(action: start) {
                Group {
                    if progress.due > 0 {
                        Label("Review \(progress.due) cards", systemImage: "rectangle.stack.fill")
                    } else {
                        Label("All Caught Up", systemImage: "checkmark.circle.fill")
                    }
                }
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4)
                .foregroundStyle(Color.onAccent)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.ink)
            .controlSize(.large)
            .disabled(progress.due == 0)
            if progress.due == 0, let next = progress.nextDue {
                Text("Next review: \(ReviewDate.text(next))")
                    .font(.footnote)
                    .foregroundStyle(Color.softInk)
            }
        }
        .padding(.horizontal)
        .padding(.top, 10)
        .padding(.bottom, 6)
        .background(.bar)
    }
}

struct CardRow: View {
    let card: Card
    let isDue: Bool

    var body: some View {
        HStack(spacing: 12) {
            BoxChip(box: card.box)
            VStack(alignment: .leading, spacing: 2) {
                Text(card.front)
                    .font(.word(.body))
                    .foregroundStyle(.primary)
                Text(card.back)
                    .font(.subheadline)
                    .foregroundStyle(Color.softInk)
            }
            Spacer(minLength: 8)
            if isDue {
                Image(systemName: "clock.fill")
                    .foregroundStyle(Color.marigold)
                    .accessibilityLabel(Text("Due"))
            }
        }
        .accessibilityElement(children: .combine)
    }
}

struct CardEditor: View {
    let target: CardEditorTarget
    let deck: Deck
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var front: String
    @State private var back: String

    init(target: CardEditorTarget, deck: Deck) {
        self.target = target
        self.deck = deck
        switch target {
        case .new:
            _front = State(initialValue: "")
            _back = State(initialValue: "")
        case .edit(let card):
            _front = State(initialValue: card.front)
            _back = State(initialValue: card.back)
        }
    }

    private var editingCard: Card? {
        if case .edit(let card) = target { return card }
        return nil
    }

    private var canSave: Bool {
        !TextKey.clean(front).isEmpty && !TextKey.clean(back).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        TextField("Word", text: $front)
                            .font(.word(.body, weight: .regular))
                            .textInputAutocapitalization(.never)
                        Button {
                            Speaker.shared.speak(front, language: deck.languageCode)
                        } label: {
                            Image(systemName: "speaker.wave.2.fill")
                        }
                        .buttonStyle(.borderless)
                        .disabled(TextKey.clean(front).isEmpty)
                        .accessibilityLabel(Text("Pronounce"))
                    }
                } header: {
                    Text(LanguageCatalog.name(for: deck.languageCode))
                }
                Section {
                    TextField("Translation", text: $back)
                        .textInputAutocapitalization(.never)
                } header: {
                    Text("Translation")
                }
                if let card = editingCard {
                    Section {
                        LabeledContent("Box") {
                            BoxChip(box: card.box)
                        }
                        LabeledContent("Next review") {
                            Text(ReviewDate.text(card.due))
                        }
                        Button("Start Over", role: .destructive) {
                            card.resetProgress()
                            try? context.save()
                        }
                        .disabled(card.box == 1 && Leitner.isDue(card.due, now: .now))
                    } footer: {
                        Text("Start over puts the card back into box 1 and shows it in the next review.")
                    }
                }
            }
            .navigationTitle(editingCard == nil ? Text("New Card") : Text("Edit Card"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(!canSave)
                }
            }
        }
    }

    private func save() {
        guard canSave else { return }
        let cleanFront = TextKey.clean(front)
        let cleanBack = TextKey.clean(back)
        if let card = editingCard {
            card.front = cleanFront
            card.back = cleanBack
        } else {
            let card = Card(front: cleanFront, back: cleanBack)
            context.insert(card)
            deck.cards.append(card)
        }
        try? context.save()
        dismiss()
    }
}
