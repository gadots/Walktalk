import Foundation

/// Offline, instant transcript cleanup — no LLM, no network.
///
/// Walktalk is local-first, so the default cleanup pass is deterministic and
/// runs on-device in microseconds. It handles the common dictation fixes:
/// trimming, collapsing whitespace, dropping leading filler words, capitalizing
/// sentences, and converting a few spoken punctuation words. It intentionally
/// does the *minimum* — it never rewrites meaning.
///
/// For heavier cleanup (reflowing, tone, name spelling from context) an optional
/// on-device LLM pass (Apple Foundation Models on macOS 26, or a small MLX
/// model) can be layered on top later behind a setting. The cloud
/// `PostProcessingService` remains available for users who opt into it.
struct LocalCleanupService {
    /// Filler words removed when they stand alone as a token. Kept conservative
    /// to avoid eating real words. Covers English and Spanish (primary locales).
    private let fillerWords: Set<String> = [
        "um", "uh", "uhh", "umm", "er", "erm", "hmm", "mmm", "like",
        "eh", "este", "ehh", "mmm", "osea",
    ]

    /// Spoken punctuation → symbol. Applied case-insensitively on word boundaries.
    private let spokenPunctuation: [(spoken: String, symbol: String)] = [
        ("comma", ","), ("coma", ","),
        ("period", "."), ("full stop", "."), ("punto", "."),
        ("question mark", "?"), ("signo de interrogación", "?"),
        ("exclamation mark", "!"), ("exclamation point", "!"),
        ("new line", "\n"), ("newline", "\n"), ("nueva línea", "\n"),
        ("new paragraph", "\n\n"), ("nuevo párrafo", "\n\n"),
    ]

    func clean(_ raw: String) -> String {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return "" }

        text = applySpokenPunctuation(to: text)
        text = removeFiller(from: text)
        text = collapseWhitespace(in: text)
        text = capitalizeSentences(in: text)
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func applySpokenPunctuation(to text: String) -> String {
        var result = text
        for (spoken, symbol) in spokenPunctuation {
            // Replace " word " (and trailing) with the symbol, tightening the
            // space before punctuation marks.
            let pattern = "\\b\(NSRegularExpression.escapedPattern(for: spoken))\\b"
            if let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) {
                let range = NSRange(result.startIndex..., in: result)
                let replacement = symbol == "\n" || symbol == "\n\n" ? symbol : symbol + " "
                result = regex.stringByReplacingMatches(in: result, range: range, withTemplate: replacement)
            }
        }
        // Tidy " ," / " ." spacing produced above.
        result = result.replacingOccurrences(of: " ,", with: ",")
        result = result.replacingOccurrences(of: " .", with: ".")
        result = result.replacingOccurrences(of: " ?", with: "?")
        result = result.replacingOccurrences(of: " !", with: "!")
        return result
    }

    private func removeFiller(from text: String) -> String {
        let tokens = text.split(separator: " ", omittingEmptySubsequences: true)
        let kept = tokens.filter { token in
            let bare = token.lowercased().trimmingCharacters(in: .punctuationCharacters)
            return !fillerWords.contains(bare)
        }
        return kept.joined(separator: " ")
    }

    private func collapseWhitespace(in text: String) -> String {
        let collapsed = text.replacingOccurrences(
            of: "[ \\t]{2,}",
            with: " ",
            options: .regularExpression
        )
        return collapsed.replacingOccurrences(
            of: "\\n{3,}",
            with: "\n\n",
            options: .regularExpression
        )
    }

    private func capitalizeSentences(in text: String) -> String {
        var result = ""
        var capitalizeNext = true
        for char in text {
            if capitalizeNext, char.isLetter {
                result.append(Character(char.uppercased()))
                capitalizeNext = false
            } else {
                result.append(char)
                if char == "." || char == "!" || char == "?" || char == "\n" {
                    capitalizeNext = true
                }
            }
        }
        return result
    }
}
