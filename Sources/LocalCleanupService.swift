import Foundation

/// Offline, instant transcript cleanup — no LLM, no network.
///
/// Walktalk is local-first, so the default cleanup pass is deterministic and
/// runs on-device in microseconds. Whisper already punctuates and capitalizes,
/// so this pass intentionally does the *minimum* and never rewrites meaning:
///
/// - trims and collapses whitespace,
/// - removes hesitation sounds that are never real words ("um", "ehh", "mmm"),
/// - converts explicit, unambiguous spoken punctuation ("new line",
///   "punto y coma", "abrir signo de interrogación"),
/// - capitalizes the first letter of each sentence.
///
/// Words that are also real words are deliberately left alone: "like",
/// "este" ("este libro"), "punto" ("punto de vista"), "coma" ("entró en
/// coma"), "period" ("trial period").
struct LocalCleanupService {
    /// Hesitation sounds removed wherever they appear as a standalone word,
    /// together with a comma that directly follows them ("um, I think").
    /// Matched case-insensitively; repeated letters are allowed ("ummm").
    private static let fillerPattern =
        "(?<![\\p{L}\\p{N}'’\\-])(?:u+m+|u+h+|e+r+m+|h+m+|m{3,}|e+h{2,}|e+m{2,})(?![\\p{L}\\p{N}'’\\-])[ \\t]*,?"

    /// Explicit spoken punctuation → symbol. Longer phrases first so
    /// "punto y coma" wins over any shorter overlap.
    private static let spokenPunctuation: [(spoken: String, symbol: String)] = [
        ("abrir signo de interrogación", "¿"),
        ("cerrar signo de interrogación", "?"),
        ("abrir signo de exclamación", "¡"),
        ("cerrar signo de exclamación", "!"),
        ("signo de interrogación", "?"),
        ("signo de exclamación", "!"),
        ("punto y aparte", ".\n"),
        ("punto y coma", ";"),
        ("nuevo párrafo", "\n\n"),
        ("nueva línea", "\n"),
        ("new paragraph", "\n\n"),
        ("new line", "\n"),
        ("newline", "\n"),
        ("question mark", "?"),
        ("exclamation mark", "!"),
        ("exclamation point", "!"),
        ("full stop", "."),
        ("semicolon", ";"),
        ("comma", ","),
    ]

    /// Lowercased words that end in "." without ending the sentence.
    private static let abbreviations: Set<String> = [
        "e.g", "i.e", "etc", "vs", "mr", "mrs", "ms", "dr", "sr", "sra", "srta", "ej", "p.ej", "approx",
    ]

    func clean(_ raw: String) -> String {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return "" }

        text = Self.removeFillers(from: text)
        text = Self.applySpokenPunctuation(to: text)
        text = Self.tidyPunctuationAndWhitespace(in: text)
        text = Self.capitalizeSentences(in: text)
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Steps

    static func removeFillers(from text: String) -> String {
        replace(fillerPattern, in: text, with: "", options: [.caseInsensitive])
    }

    static func applySpokenPunctuation(to text: String) -> String {
        var result = text
        for (spoken, symbol) in spokenPunctuation {
            // Whole phrase only: not inside a word or a hyphenated compound
            // ("comma-separated"). Swallow a comma or period Whisper may have
            // put right after the spoken word ("hello comma, world").
            let escaped = NSRegularExpression.escapedPattern(for: spoken)
            let pattern = "(?<![\\p{L}\\p{N}\\-])\(escaped)(?![\\p{L}\\p{N}\\-])[,.]?"
            let template = NSRegularExpression.escapedTemplate(for: symbol)
            result = replace(pattern, in: result, with: template, options: [.caseInsensitive])
        }
        return result
    }

    static func tidyPunctuationAndWhitespace(in text: String) -> String {
        var result = text
        // No space before closing punctuation.
        result = replace("[ \\t]+([,.;:?!])", in: result, with: "$1")
        // No space after opening Spanish marks.
        result = replace("([¿¡])[ \\t]+", in: result, with: "$1")
        // Doubled separators from Whisper punctuation plus a spoken command.
        result = replace("([,;:])[ \\t]*[,;:]", in: result, with: "$1")
        result = replace(",[ \\t]*\\.", in: result, with: ".")
        // Spaces and tabs never touch a newline.
        result = replace("[ \\t]*\\n[ \\t]*", in: result, with: "\n")
        result = replace("[ \\t]{2,}", in: result, with: " ")
        result = replace("\\n{3,}", in: result, with: "\n\n")
        return result
    }

    static func capitalizeSentences(in text: String) -> String {
        let chars = Array(text)
        var result = ""
        result.reserveCapacity(text.utf8.count)
        var capitalizeNext = true
        var index = 0

        while index < chars.count {
            let char = chars[index]

            if char.isLetter {
                if capitalizeNext {
                    var end = index
                    while end < chars.count, chars[end].isLetter { end += 1 }
                    let word = chars[index..<end]
                    // Leave words with inner capitals alone ("iPhone", "eBay").
                    let hasInnerCapital = word.dropFirst().contains { $0.isUppercase }
                    result += hasInnerCapital ? String(char) : String(char).uppercased()
                    capitalizeNext = false
                } else {
                    result.append(char)
                }
                index += 1
                continue
            }

            result.append(char)
            switch char {
            case "\n":
                capitalizeNext = true
            case ".", "!", "?":
                let nextIsSpace = index + 1 < chars.count && chars[index + 1].isWhitespace
                if nextIsSpace && !(char == "." && endsWithAbbreviation(chars, before: index)) {
                    capitalizeNext = true
                } else if !nextIsSpace {
                    capitalizeNext = false
                }
            default:
                // Digits end the "start of sentence" state ("3 apples").
                if char.isNumber { capitalizeNext = false }
            }
            index += 1
        }
        return result
    }

    // MARK: - Helpers

    private static func endsWithAbbreviation(_ chars: [Character], before dotIndex: Int) -> Bool {
        var start = dotIndex
        while start > 0, chars[start - 1].isLetter || chars[start - 1] == "." { start -= 1 }
        guard start < dotIndex else { return false }
        let token = String(chars[start..<dotIndex]).lowercased()
        return abbreviations.contains(token)
    }

    private static func replace(
        _ pattern: String,
        in text: String,
        with template: String,
        options: NSRegularExpression.Options = []
    ) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: options) else { return text }
        let range = NSRange(text.startIndex..., in: text)
        return regex.stringByReplacingMatches(in: text, range: range, withTemplate: template)
    }
}
