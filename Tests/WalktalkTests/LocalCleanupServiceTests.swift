import XCTest
@testable import Walktalk

final class LocalCleanupServiceTests: XCTestCase {
    private let cleanup = LocalCleanupService()

    private func assertClean(_ input: String, _ expected: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(cleanup.clean(input), expected, file: file, line: line)
    }

    func testKeepsRealWordsThatLookLikeFillers() {
        assertClean("I like it.", "I like it.")
        assertClean("It looks like rain.", "It looks like rain.")
        assertClean("Este libro es mío.", "Este libro es mío.")
        assertClean("Me gusta este.", "Me gusta este.")
        assertClean("It's 5 mm wide.", "It's 5 mm wide.")
    }

    func testKeepsRealWordsThatLookLikePunctuationCommands() {
        assertClean("desde mi punto de vista", "Desde mi punto de vista")
        assertClean("Entró en coma.", "Entró en coma.")
        assertClean("The trial period ends soon.", "The trial period ends soon.")
        assertClean("a comma-separated list", "A comma-separated list")
    }

    func testRemovesHesitationSounds() {
        assertClean("So, um, I think so.", "So, I think so.")
        assertClean("Um, so I think.", "So I think.")
        assertClean("uhh what was it", "What was it")
        assertClean("I think um.", "I think.")
        assertClean("Mmm no sé", "No sé")
        assertClean("uh-oh", "Uh-oh")
    }

    func testSpokenPunctuation() {
        assertClean("hello comma world", "Hello, world")
        assertClean("hello comma, world", "Hello, world")
        assertClean("hello new line world", "Hello\nWorld")
        assertClean("Hola punto y coma adiós", "Hola; adiós")
        assertClean("Fin punto y aparte siguiente", "Fin.\nSiguiente")
        assertClean(
            "abrir signo de interrogación cómo estás cerrar signo de interrogación",
            "¿Cómo estás?"
        )
    }

    func testCapitalizationDoesNotBreakDotsInsideWords() {
        assertClean("Visit example.com today.", "Visit example.com today.")
        assertClean("It costs 3.5 dollars.", "It costs 3.5 dollars.")
        assertClean("e.g. this works", "E.g. this works")
        assertClean("Mr. Smith arrived.", "Mr. Smith arrived.")
        assertClean("iPhone is great.", "iPhone is great.")
        assertClean("hello. how are you", "Hello. How are you")
    }

    func testNumbersAreUntouched() {
        assertClean("The meeting is at 3:45.", "The meeting is at 3:45.")
        assertClean("That costs 1,000 dollars.", "That costs 1,000 dollars.")
    }

    func testMultiCharacterUppercaseDoesNotCrash() {
        XCTAssertEqual(cleanup.clean("ﬁne"), "FIne")
    }
}
