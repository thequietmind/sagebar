import Foundation
import XCTest

/// Source checks that SageBar can't send Sparkle a system profile or extend the feed URL. The SageBar target, where
/// the updater lives, has no test target of its own.
final class UpdatePrivacyTests: XCTestCase {
    private let packageRoot = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private func swiftSources() throws -> String {
        let sources = packageRoot.appending(path: "Sources")
        let files = try XCTUnwrap(FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil))
            .compactMap { $0 as? URL }
            .filter { $0.pathExtension == "swift" }
        XCTAssertFalse(files.isEmpty)
        return try files.map { try String(contentsOf: $0, encoding: .utf8) }.joined(separator: "\n")
    }

    private func buildScript() throws -> String {
        try String(contentsOf: packageRoot.appending(path: "Scripts/build-app.sh"), encoding: .utf8)
    }

    func testUpdaterDelegateAllowsNoSystemProfileKeys() throws {
        let emptyAllowList = try Regex(#"func allowedSystemProfileKeys\(for updater: SPUUpdater\) -> \[String\]\? \{\s*\[\]\s*\}"#)
        XCTAssertTrue(try swiftSources().contains(emptyAllowList))
    }

    func testNoCodeAddsFeedParametersOrSetsSystemProfiling() throws {
        let sources = try swiftSources()
        XCTAssertFalse(sources.contains("feedParameters"))
        XCTAssertFalse(sources.contains("sendsSystemProfile"))
        XCTAssertFalse(sources.contains("feedURLString"))
        XCTAssertFalse(sources.contains("setFeedURL"))
        XCTAssertFalse(sources.contains("SUEnableSystemProfiling"))
    }

    func testInfoPlistUsesThePlainFeedURLWithoutSystemProfiling() throws {
        let script = try buildScript()
        XCTAssertTrue(script.contains("<key>SUFeedURL</key><string>https://sagebar.io/appcast.xml</string>"))
        XCTAssertFalse(script.contains("SUEnableSystemProfiling"))
    }
}
