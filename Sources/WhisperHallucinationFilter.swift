import Foundation

/// Guards shared by the on-device and cloud Whisper paths against text that
/// Whisper invents on silence, background noise or very short clips
/// ("Thank you.", "Subtítulos realizados por la comunidad de Amara.org").
enum WhisperHallucinationFilter {
    /// Clips shorter than this are not sent to Whisper at all: an accidental
    /// tap of the shortcut (or Fn+Delete) records ~100-200 ms of silence,
    /// which Whisper often turns into a phrase that would then be pasted.
    static let minimumSpeechDuration: TimeInterval = 0.3

    /// Phrases Whisper produces on silence. They are only dropped when Whisper
    /// itself reports a meaningful no-speech probability, so real speech
    /// ("gracias", "thank you") still goes through.
    static let phrases: Set<String> = [
        "thank you",
        "thank you for watching",
        "thank you very much",
        "thank you so much",
        "thanks for watching",
        "please subscribe",
        "like and subscribe",
        "subtitles by",
        "subtitles by the amara.org community",
        "you",
        "gracias",
        "gracias por ver",
        "gracias por ver el video",
        "gracias por ver el vídeo",
        "muchas gracias",
        "suscríbete",
        "suscríbete al canal",
        "no olvides suscribirte",
        "subtítulos realizados por la comunidad de amara.org",
        "subtítulos por la comunidad de amara.org",
    ]

    /// Credits that never come from real dictation: dropped whatever the
    /// no-speech probability says.
    private static let alwaysDrop = [
        "amara.org",
        "subtítulos realizados por",
        "subtitles by the",
    ]

    /// Matches the cloud filter: tuned on ~500 samples, kept conservative.
    static let noSpeechThreshold = 0.1

    static func normalize(_ text: String) -> String {
        text
            .lowercased()
            .trimmingCharacters(in: CharacterSet.punctuationCharacters.union(.whitespacesAndNewlines))
            .replacingOccurrences(of: "¡", with: "")
            .replacingOccurrences(of: "¿", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// True when `text` should be dropped instead of pasted.
    /// - Parameter noSpeechProb: Whisper's no-speech probability for the first
    ///   segment, or nil when the provider didn't report one.
    static func isLikelyHallucination(text: String, noSpeechProb: Double?) -> Bool {
        let normalized = normalize(text)
        guard !normalized.isEmpty else { return false }
        if alwaysDrop.contains(where: { normalized.contains($0) }) {
            return true
        }
        guard phrases.contains(normalized), let noSpeechProb else { return false }
        return noSpeechProb >= noSpeechThreshold
    }

    /// Removes Whisper special or timestamp tokens such as `<|es|>` or
    /// `<|0.00|>` that some decoders leave in the text.
    static func stripSpecialTokens(_ text: String) -> String {
        text.replacingOccurrences(of: "<\\|[^|>]*\\|>", with: "", options: .regularExpression)
    }
}
