import SwiftData
import SwiftUI

/// Paste lines like "gato — cat": every line becomes a card.
struct ImportView: View {
    let deck: Deck
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var text: String

    init(deck: Deck, initialText: String = "") {
        self.deck = deck
        _text = State(initialValue: initialText)
    }

    var body: some View {
        let parsed = CardImport.parse(text)
        let existing = deck.cards.map { CardImport.Pair(front: $0.front, back: $0.back) }
        let fresh = CardImport.newPairs(parsed.pairs, existing: existing)
        let duplicates = parsed.pairs.count - fresh.count
        NavigationStack {
            Form {
                Section {
                    TextEditor(text: $text)
                        .font(.word(.body, weight: .regular))
                        .frame(minHeight: 170)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .overlay(alignment: .topLeading) {
                            if text.isEmpty {
                                Text(verbatim: "gato — cat\nperro — dog\nla casa — house")
                                    .font(.word(.body, weight: .regular))
                                    .foregroundStyle(Color.softInk.opacity(0.6))
                                    .padding(.top, 8)
                                    .padding(.leading, 5)
                                    .allowsHitTesting(false)
                                    .accessibilityHidden(true)
                            }
                        }
                        .accessibilityLabel(Text("Words to import"))
                } header: {
                    Text("One card per line")
                } footer: {
                    Text("Write the word, a dash and the translation. A tab or “=” works too.")
                }

                Section {
                    LabeledContent {
                        Text(fresh.count, format: .number)
                            .monospacedDigit()
                            .fontWeight(.semibold)
                            .foregroundStyle(fresh.isEmpty ? Color.softInk : Color.knowGreen)
                    } label: {
                        Label("New cards", systemImage: "plus.rectangle.on.rectangle")
                    }
                    if duplicates > 0 {
                        LabeledContent {
                            Text(duplicates, format: .number)
                                .monospacedDigit()
                        } label: {
                            Label("Already in the deck", systemImage: "equal.circle")
                        }
                    }
                    if parsed.skippedLines > 0 {
                        LabeledContent {
                            Text(parsed.skippedLines, format: .number)
                                .monospacedDigit()
                                .foregroundStyle(Color.againCoral)
                        } label: {
                            Label("Lines without a dash", systemImage: "exclamationmark.triangle")
                        }
                    }
                }

                if !fresh.isEmpty {
                    Section {
                        ForEach(Array(fresh.prefix(100).enumerated()), id: \.offset) { _, pair in
                            HStack(alignment: .firstTextBaseline, spacing: 12) {
                                Text(pair.front)
                                    .font(.word(.body))
                                Spacer(minLength: 8)
                                Text(pair.back)
                                    .foregroundStyle(Color.softInk)
                                    .multilineTextAlignment(.trailing)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    } header: {
                        Text("Preview")
                    }
                }
            }
            .navigationTitle("Import Words")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add \(fresh.count)") { add(fresh) }
                        .disabled(fresh.isEmpty)
                }
            }
        }
    }

    private func add(_ pairs: [CardImport.Pair]) {
        let start = Date.now
        for (offset, pair) in pairs.enumerated() {
            let card = Card(
                front: pair.front,
                back: pair.back,
                due: start,
                createdAt: start.addingTimeInterval(Double(offset) * 0.001)
            )
            context.insert(card)
            deck.cards.append(card)
        }
        try? context.save()
        dismiss()
    }
}
