import XCTest
@testable import Walktalk

final class WhisperHallucinationFilterTests: XCTestCase {
    func testDropsKnownPhrasesWhenWhisperReportsNoSpeech() {
        XCTAssertTrue(WhisperHallucinationFilter.isLikelyHallucination(text: "Thank you.", noSpeechProb: 0.4))
        XCTAssertTrue(WhisperHallucinationFilter.isLikelyHallucination(text: "¡Gracias por ver el video!", noSpeechProb: 0.2))
    }

    func testKeepsRealSpeech() {
        XCTAssertFalse(WhisperHallucinationFilter.isLikelyHallucination(text: "Thank you.", noSpeechProb: 0.01))
        XCTAssertFalse(WhisperHallucinationFilter.isLikelyHallucination(text: "Gracias", noSpeechProb: nil))
        XCTAssertFalse(WhisperHallucinationFilter.isLikelyHallucination(text: "Mandale el informe a Juan.", noSpeechProb: 0.5))
        XCTAssertFalse(WhisperHallucinationFilter.isLikelyHallucination(text: "", noSpeechProb: 0.9))
    }

    func testAlwaysDropsSubtitleCredits() {
        XCTAssertTrue(WhisperHallucinationFilter.isLikelyHallucination(
            text: "Subtítulos realizados por la comunidad de Amara.org",
            noSpeechProb: nil
        ))
        XCTAssertTrue(WhisperHallucinationFilter.isLikelyHallucination(
            text: "Subtitles by the Amara.org community",
            noSpeechProb: 0.0
        ))
    }

    func testStripsSpecialTokens() {
        XCTAssertEqual(
            WhisperHallucinationFilter.stripSpecialTokens("<|startoftranscript|><|es|>Hola<|0.00|> mundo"),
            "Hola mundo"
        )
        XCTAssertEqual(WhisperHallucinationFilter.stripSpecialTokens("a < b | c > d"), "a < b | c > d")
    }
}
