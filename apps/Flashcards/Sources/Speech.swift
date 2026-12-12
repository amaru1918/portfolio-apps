import AVFoundation
import Foundation

/// Pronounces words with the voices built into iOS. Works without internet.
@MainActor
final class Speaker {
    static let shared = Speaker()

    private let synthesizer = AVSpeechSynthesizer()

    private init() {}

    func speak(_ text: String, language: String) {
        let words = TextKey.clean(text)
        guard !words.isEmpty else { return }
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio, options: [.mixWithOthers])
        try? session.setActive(true)
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        let utterance = AVSpeechUtterance(string: words)
        utterance.voice = AVSpeechSynthesisVoice(language: language)
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.9
        synthesizer.speak(utterance)
    }
}

struct LanguageOption: Identifiable, Hashable {
    let code: String
    let name: String

    var id: String { code }
}

enum LanguageCatalog {
    /// Languages that have a voice on this device, sorted by name.
    /// The current code is kept even if its voice is missing.
    static func options(including current: String) -> [LanguageOption] {
        var codes = Set(AVSpeechSynthesisVoice.speechVoices().map(\.language))
        codes.insert(current)
        return codes
            .map { LanguageOption(code: $0, name: name(for: $0)) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    static func name(for code: String) -> String {
        Locale.current.localizedString(forIdentifier: code) ?? code
    }

    /// "es-ES" → "ES" for the small badge.
    static func shortCode(_ code: String) -> String {
        String(code.prefix(2)).uppercased()
    }

    /// People who use English usually learn Spanish here; everyone else most often learns English.
    static var defaultCode: String {
        let preferred = Locale.preferredLanguages.first ?? "en"
        return preferred.hasPrefix("en") ? "es-ES" : "en-US"
    }
}
