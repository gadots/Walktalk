import XCTest
@testable import Walktalk

final class DictationShortcutSessionControllerTests: XCTestCase {
    func testToggleShortcutStartsAndStopsAfterRelease() {
        let controller = DictationShortcutSessionController()
        XCTAssertEqual(controller.handle(event: .toggleActivated, isTranscribing: false), .start(.toggle))
        XCTAssertNil(controller.handle(event: .toggleDeactivated, isTranscribing: false))
        XCTAssertEqual(controller.handle(event: .toggleActivated, isTranscribing: false), .stop)
        XCTAssertNil(controller.activeMode)
    }

    func testManualStartWithNoKeyHeldStopsOnFirstTogglePress() {
        let controller = DictationShortcutSessionController()
        controller.beginManual(mode: .toggle, armed: true)
        XCTAssertEqual(controller.handle(event: .toggleActivated, isTranscribing: false), .stop)
    }

    func testManualStartWhileKeyHeldWaitsForRelease() {
        let controller = DictationShortcutSessionController()
        controller.beginManual(mode: .toggle, armed: false)
        XCTAssertNil(controller.handle(event: .toggleActivated, isTranscribing: false))
        XCTAssertNil(controller.handle(event: .toggleDeactivated, isTranscribing: false))
        XCTAssertEqual(controller.handle(event: .toggleActivated, isTranscribing: false), .stop)
    }

    func testHoldSessionStopsOnRelease() {
        let controller = DictationShortcutSessionController()
        XCTAssertEqual(controller.handle(event: .holdActivated, isTranscribing: false), .start(.hold))
        XCTAssertEqual(controller.handle(event: .holdDeactivated, isTranscribing: false), .stop)
    }

    func testIgnoresShortcutsWhileTranscribing() {
        let controller = DictationShortcutSessionController()
        XCTAssertNil(controller.handle(event: .holdActivated, isTranscribing: true))
        XCTAssertNil(controller.activeMode)
    }
}
