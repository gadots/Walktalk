import XCTest
@testable import Walktalk

final class SmokeTests: XCTestCase {
    func testLocalCleanupTrimsWhitespace() {
        XCTAssertEqual(LocalCleanupService().clean("  hello world  "), "Hello world")
    }

    func testLocalCleanupEmptyInput() {
        XCTAssertEqual(LocalCleanupService().clean("   "), "")
    }
}
