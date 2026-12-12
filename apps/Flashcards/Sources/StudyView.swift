import SwiftData
import SwiftUI

struct StudyView: View {
    let deck: Deck
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var queue: [Card]
    @State private var index: Int
    @State private var showingBack: Bool
    @State private var angle: Double = 0
    @State private var isTurning = false
    @State private var knownCount: Int
    @State private var againCount = 0

    init(deck: Deck, startIndex: Int = 0, startFlipped: Bool = false) {
        self.deck = deck
        let cards = deck.dueCards(now: .now)
        let start = min(max(startIndex, 0), cards.count)
        _queue = State(initialValue: cards)
        _index = State(initialValue: start)
        _showingBack = State(initialValue: startFlipped)
        _knownCount = State(initialValue: start)
    }

    var body: some View {
        VStack(spacing: 20) {
            header
            if queue.isEmpty {
                nothingToReview
            } else if index < queue.count {
                let card = queue[index]
                cardView(card)
                    .id(index)
                    .transition(.opacity)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                controls(card)
            } else {
                summary
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(Color.pageBackground.ignoresSafeArea())
        .sensoryFeedback(.success, trigger: knownCount)
        .sensoryFeedback(.impact(weight: .light), trigger: againCount)
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 14) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.softInk)
                    .frame(width: 40, height: 40)
                    .background(Color.cardBackground, in: Circle())
            }
            .accessibilityLabel(Text("Close"))
            if !queue.isEmpty {
                ProgressView(value: Double(min(index, queue.count)), total: Double(queue.count))
                    .tint(Color.ink)
                    .accessibilityHidden(true)
                Text(verbatim: "\(min(index + 1, queue.count)) / \(queue.count)")
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(Color.softInk)
                    .accessibilityLabel(Text("Card \(min(index + 1, queue.count)) of \(queue.count)"))
            } else {
                Spacer()
            }
        }
    }

    // MARK: - Card

    private func cardView(_ card: Card) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .fill(Color.cardBackground)
                .shadow(color: Color.ink.opacity(0.18), radius: 20, y: 10)
            if showingBack {
                backFace(card)
            } else {
                frontFace(card)
            }
        }
        .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
        .contentShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .onTapGesture { turn() }
        .accessibilityAction(named: Text("Turn the card")) { turn() }
    }

    private func frontFace(_ card: Card) -> some View {
        VStack(spacing: 20) {
            cardTopLine(card)
            Spacer(minLength: 0)
            Text(card.front)
                .font(.word(.largeTitle, weight: .bold))
                .multilineTextAlignment(.center)
                .lineLimit(4)
                .minimumScaleFactor(0.5)
            Button {
                Speaker.shared.speak(card.front, language: deck.languageCode)
            } label: {
                Label("Pronounce", systemImage: "speaker.wave.2.fill")
                    .font(.headline)
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .tint(Color.ink)
            Spacer(minLength: 0)
            Text("Tap the card to see the translation")
                .font(.footnote)
                .foregroundStyle(Color.softInk)
                .multilineTextAlignment(.center)
        }
        .padding(24)
    }

    private func backFace(_ card: Card) -> some View {
        VStack(spacing: 16) {
            cardTopLine(card)
            Spacer(minLength: 0)
            HStack(spacing: 8) {
                Text(card.front)
                    .font(.word(.title3, weight: .regular))
                    .foregroundStyle(Color.softInk)
                    .multilineTextAlignment(.center)
                Button {
                    Speaker.shared.speak(card.front, language: deck.languageCode)
                } label: {
                    Image(systemName: "speaker.wave.2.fill")
                        .font(.subheadline)
                }
                .buttonStyle(.borderless)
                .tint(Color.ink)
                .accessibilityLabel(Text("Pronounce"))
            }
            Capsule()
                .fill(Color.ink.opacity(0.25))
                .frame(width: 56, height: 4)
                .accessibilityHidden(true)
            Text(card.back)
                .font(.system(.largeTitle, design: .rounded).weight(.bold))
                .foregroundStyle(Color.ink)
                .multilineTextAlignment(.center)
                .lineLimit(4)
                .minimumScaleFactor(0.5)
            Spacer(minLength: 0)
            Text("Did you remember it?")
                .font(.footnote)
                .foregroundStyle(Color.softInk)
        }
        .padding(24)
    }

    private func cardTopLine(_ card: Card) -> some View {
        HStack {
            HStack(spacing: 6) {
                BoxChip(box: card.box)
                Text("Box \(Leitner.clamped(card.box))")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.softInk)
                    .accessibilityHidden(true)
            }
            Spacer()
            Text(LanguageCatalog.name(for: deck.languageCode))
                .font(.caption)
                .foregroundStyle(Color.softInk)
                .lineLimit(1)
        }
    }

    // MARK: - Answer buttons

    @ViewBuilder
    private func controls(_ card: Card) -> some View {
        if showingBack {
            HStack(spacing: 14) {
                answerButton("Don't Know", systemImage: "arrow.uturn.backward", color: .againCoral) {
                    answer(card, known: false)
                }
                answerButton("Know", systemImage: "checkmark", color: .knowGreen) {
                    answer(card, known: true)
                }
            }
        } else {
            Button {
                turn()
            } label: {
                Label("Show Translation", systemImage: "arrow.left.arrow.right")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .foregroundStyle(Color.onAccent)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.ink)
            .controlSize(.large)
        }
    }

    private func answerButton(
        _ title: LocalizedStringKey,
        systemImage: String,
        color: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.headline)
                .frame(maxWidth: .infinity, minHeight: 44)
                .foregroundStyle(Color.onAccent)
        }
        .buttonStyle(.borderedProminent)
        .tint(color)
        .controlSize(.large)
        .disabled(isTurning)
    }

    private func turn() {
        guard !isTurning else { return }
        if reduceMotion {
            showingBack.toggle()
            return
        }
        isTurning = true
        // Turn to the edge, swap the face while it is invisible, then turn back to face the user.
        Task {
            withAnimation(.easeIn(duration: 0.16)) {
                angle = 90
            }
            try? await Task.sleep(for: .milliseconds(160))
            showingBack.toggle()
            var instant = Transaction()
            instant.disablesAnimations = true
            withTransaction(instant) {
                angle = -90
            }
            try? await Task.sleep(for: .milliseconds(20))
            withAnimation(.easeOut(duration: 0.22)) {
                angle = 0
            }
            try? await Task.sleep(for: .milliseconds(220))
            isTurning = false
        }
    }

    private func answer(_ card: Card, known: Bool) {
        card.answer(known: known)
        try? context.save()
        if known {
            knownCount += 1
        } else {
            againCount += 1
        }
        withAnimation(.easeInOut(duration: 0.2)) {
            showingBack = false
            angle = 0
            index += 1
        }
    }

    // MARK: - End of session

    private var summary: some View {
        VStack(spacing: 18) {
            Spacer()
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 64))
                .foregroundStyle(Color.knowGreen)
                .accessibilityHidden(true)
            Text("Session Complete")
                .font(.largeTitle.bold())
                .multilineTextAlignment(.center)
            HStack(spacing: 14) {
                StatTile(value: knownCount, title: "Known", color: .knowGreen)
                StatTile(value: againCount, title: "To Repeat", color: .againCoral)
            }
            if let next = deck.progress(now: .now).nextDue, deck.progress(now: .now).due == 0 {
                Text("Next review: \(ReviewDate.text(next))")
                    .font(.subheadline)
                    .foregroundStyle(Color.softInk)
            }
            Spacer()
            Button {
                dismiss()
            } label: {
                Text("Done")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .foregroundStyle(Color.onAccent)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.ink)
            .controlSize(.large)
        }
    }

    private var nothingToReview: some View {
        VStack {
            ContentUnavailableView {
                Label("Nothing to Review", systemImage: "checkmark.circle")
            } description: {
                Text("All cards in this deck are scheduled for later.")
            }
            Button {
                dismiss()
            } label: {
                Text("Done")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .foregroundStyle(Color.onAccent)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.ink)
            .controlSize(.large)
        }
    }
}

struct StatTile: View {
    let value: Int
    let title: LocalizedStringKey
    let color: Color

    var body: some View {
        VStack(spacing: 4) {
            Text(value, format: .number)
                .font(.system(.largeTitle, design: .rounded).weight(.bold))
                .monospacedDigit()
                .foregroundStyle(color)
            Text(title)
                .font(.subheadline)
                .foregroundStyle(Color.softInk)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .background(Color.cardBackground, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}
