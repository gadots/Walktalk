import XCTest
@testable import Walktalk

final class UpdateManagerTests: XCTestCase {
    func testUpdatesNeverComeFromUpstreamFreeFlow() {
        XCTAssertFalse(UpdateManager.updateRepository.lowercased().contains("freeflow"))
        XCTAssertEqual(UpdateManager.releaseAssetName, "Walktalk.dmg")
    }

    func testOnlyHTTPSGitHubDownloadsAreTrusted() {
        XCTAssertTrue(UpdateManager.isTrustedDownloadURL(URL(string: "https://github.com/gadots/Walktalk/releases/download/v0.2.0/Walktalk.dmg")!))
        XCTAssertTrue(UpdateManager.isTrustedDownloadURL(URL(string: "https://objects.githubusercontent.com/abc")!))
        XCTAssertFalse(UpdateManager.isTrustedDownloadURL(URL(string: "http://github.com/gadots/Walktalk/releases/download/v0.2.0/Walktalk.dmg")!))
        XCTAssertFalse(UpdateManager.isTrustedDownloadURL(URL(string: "https://github.com.evil.example/Walktalk.dmg")!))
        XCTAssertFalse(UpdateManager.isTrustedDownloadURL(URL(string: "https://example.com/Walktalk.dmg")!))
    }

    func testRefusesToReplaceTranslocatedOrMountedApps() {
        XCTAssertFalse(UpdateManager.canReplaceApp(at: "/private/var/folders/xy/T/AppTranslocation/ABC/d/Walktalk.app"))
        XCTAssertFalse(UpdateManager.canReplaceApp(at: "/Volumes/Walktalk/Walktalk.app"))
    }

    func testRejectsAnUnrelatedApp() {
        let finder = URL(fileURLWithPath: "/System/Library/CoreServices/Finder.app")
        XCTAssertThrowsError(try UpdateManager.verifyStagedApp(at: finder))
    }
}
