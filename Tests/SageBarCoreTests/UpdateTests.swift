import Foundation
import XCTest
@testable import SageBarCore

final class UpdateTests: XCTestCase {
    private let appBundle = URL(fileURLWithPath: "/Applications/SageBar.app", isDirectory: true)
    private let publicKey = "pfIShU4dEXqPd5ObYNfDBiQWcXozk7estwzTnF9BamQ="

    func testUpdaterStartsInAnAppBundleWithAPublicKeyOutsideDemoMode() {
        XCTAssertTrue(UpdaterEligibility.canStart(bundleURL: appBundle, publicKey: publicKey, isDemo: false))
    }

    func testUpdaterStaysInactiveWithoutAPublicKey() {
        XCTAssertFalse(UpdaterEligibility.canStart(bundleURL: appBundle, publicKey: nil, isDemo: false))
        XCTAssertFalse(UpdaterEligibility.canStart(bundleURL: appBundle, publicKey: "", isDemo: false))
        XCTAssertFalse(UpdaterEligibility.canStart(bundleURL: appBundle, publicKey: " \n", isDemo: false))
    }

    func testUpdaterStaysInactiveInDemoMode() {
        XCTAssertFalse(UpdaterEligibility.canStart(bundleURL: appBundle, publicKey: publicKey, isDemo: true))
    }

    func testUpdaterStaysInactiveOutsideAnAppBundle() {
        let swiftRunDirectory = URL(fileURLWithPath: "/Users/someone/sagebar/.build/debug", isDirectory: true)
        XCTAssertFalse(UpdaterEligibility.canStart(bundleURL: swiftRunDirectory, publicKey: publicKey, isDemo: false))
    }

    func testScheduledUpdateShowsReminderUntilTheSessionFinishes() {
        var reminder = UpdateReminder()
        XCTAssertNil(reminder.version)
        reminder.updateWillShow(version: "1.2.0", shownByUpdater: false)
        XCTAssertEqual(reminder.version, "1.2.0")
        reminder.sessionWillFinish()
        XCTAssertNil(reminder.version)
    }

    func testUpdatesTheUpdaterShowsItselfAddNoReminder() {
        var reminder = UpdateReminder()
        reminder.updateWillShow(version: "1.2.0", shownByUpdater: true)
        XCTAssertNil(reminder.version)
    }

    func testUpdateTheUpdaterShowsKeepsAnExistingReminder() {
        var reminder = UpdateReminder()
        reminder.updateWillShow(version: "1.2.0", shownByUpdater: false)
        reminder.updateWillShow(version: "1.2.0", shownByUpdater: true)
        XCTAssertEqual(reminder.version, "1.2.0")
    }
}
