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

    /// Every file that supplies Info.plist values: the plist itself, the project and its scheme, build settings, and
    /// scripts. Includes Config/Local.xcconfig when a developer has one.
    private func infoPlistInputs() throws -> [String: String] {
        let extensions: Set = ["plist", "xcconfig", "entitlements", "pbxproj", "xcscheme", "sh"]
        var inputs: [String: String] = [:]
        for directory in ["Config", "SageBar.xcodeproj", "Scripts"] {
            let root = packageRoot.appending(path: directory)
            let files = try XCTUnwrap(FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil))
                .compactMap { $0 as? URL }
                .filter { extensions.contains($0.pathExtension) && !$0.pathComponents.contains("xcuserdata") }
            XCTAssertFalse(files.isEmpty, "\(directory) has no build inputs")
            for file in files { inputs["\(directory)/\(file.lastPathComponent)"] = try String(contentsOf: file, encoding: .utf8) }
        }
        return inputs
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

    func testInfoPlistInputsCoverEveryFileThatSuppliesValues() throws {
        let expected: Set = [
            "Config/Info.plist", "Config/Signing.xcconfig", "SageBar.xcodeproj/project.pbxproj",
            "SageBar.xcodeproj/SageBar.xcscheme", "Scripts/build-app.sh", "Scripts/set-bundle-metadata.sh"
        ]
        XCTAssertEqual(expected.subtracting(try infoPlistInputs().keys), [])
    }

    func testInfoPlistAloneSuppliesThePlainFeedURL() throws {
        let data = try Data(contentsOf: packageRoot.appending(path: "Config/Info.plist"))
        let plist = try XCTUnwrap(PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
        XCTAssertEqual(plist["SUFeedURL"] as? String, "https://sagebar.io/appcast.xml")
        for (name, contents) in try infoPlistInputs() where name != "Config/Info.plist" {
            XCTAssertFalse(contents.contains("SUFeedURL"), "\(name) supplies a second feed URL")
        }
    }

    func testNoInfoPlistInputEnablesSystemProfiling() throws {
        for (name, contents) in try infoPlistInputs() {
            XCTAssertFalse(contents.contains("SUEnableSystemProfiling"), "\(name) enables system profiling")
        }
    }
}
