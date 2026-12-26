import Foundation
import XCTest

/// Runs Scripts/set-bundle-metadata.sh, the build phase behind every build's version, build number, and update key,
/// against a throwaway source folder.
final class BundleMetadataTests: XCTestCase {
    private let script = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "Scripts/set-bundle-metadata.sh")
    private let sourceRoot = FileManager.default.temporaryDirectory.appending(path: "BundleMetadataTests-\(UUID().uuidString)")
    private var infoPlist: URL { sourceRoot.appending(path: "Info.plist") }

    override func setUpWithError() throws {
        try FileManager.default.createDirectory(at: sourceRoot, withIntermediateDirectories: true)
        let plist = ["CFBundleName": "SageBar"]
        try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0).write(to: infoPlist)
    }

    override func tearDownWithError() throws {
        try FileManager.default.removeItem(at: sourceRoot)
    }

    func testWritesVersionBuildNumberAndKeyWithoutItsWhitespace() throws {
        let result = try setMetadata(version: "1.2.3\n", publicKey: " abc+/=\n", buildNumber: "123")
        XCTAssertEqual(result.status, 0, result.errors)
        XCTAssertEqual(try builtValues(), [
            "CFBundleName": "SageBar", "CFBundleShortVersionString": "1.2.3", "CFBundleVersion": "123", "SUPublicEDKey": "abc+/="
        ])
    }

    func testEmptyKeyRemovesTheEntryAnEarlierBuildLeft() throws {
        _ = try setMetadata(version: "1.2.3", publicKey: "abc", buildNumber: "123")
        XCTAssertEqual(try builtValues()["SUPublicEDKey"], "abc")
        let result = try setMetadata(version: "1.2.3", publicKey: "\n", buildNumber: "123")
        XCTAssertEqual(result.status, 0, result.errors)
        XCTAssertNil(try builtValues()["SUPublicEDKey"])
    }

    func testInvalidVersionFailsNamingTheFile() throws {
        let result = try setMetadata(version: "invalid", publicKey: "", buildNumber: "123")
        XCTAssertNotEqual(result.status, 0)
        XCTAssertTrue(result.errors.contains("error: VERSION must look like 1.2.3, not invalid"), result.errors)
    }

    func testInvalidKeyFailsNamingTheFile() throws {
        let result = try setMetadata(version: "1.2.3", publicKey: "abc!", buildNumber: "123")
        XCTAssertNotEqual(result.status, 0)
        XCTAssertTrue(result.errors.contains("error: SPARKLE_PUBLIC_KEY must hold a base64 EdDSA public key, not abc!"), result.errors)
    }

    private func setMetadata(version: String, publicKey: String, buildNumber: String) throws -> (status: Int32, errors: String) {
        try version.write(to: sourceRoot.appending(path: "VERSION"), atomically: true, encoding: .utf8)
        try publicKey.write(to: sourceRoot.appending(path: "SPARKLE_PUBLIC_KEY"), atomically: true, encoding: .utf8)
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/bash")
        process.arguments = [script.path]
        process.environment = [
            "PATH": "/usr/bin:/bin", "SRCROOT": sourceRoot.path, "TARGET_BUILD_DIR": sourceRoot.path,
            "INFOPLIST_PATH": infoPlist.lastPathComponent, "SAGEBAR_BUILD_NUMBER": buildNumber
        ]
        let errors = Pipe()
        process.standardError = errors
        try process.run()
        let output = errors.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return (process.terminationStatus, String(decoding: output, as: UTF8.self))
    }

    private func builtValues() throws -> [String: String] {
        let plist = try PropertyListSerialization.propertyList(from: Data(contentsOf: infoPlist), format: nil)
        return try XCTUnwrap(plist as? [String: String])
    }
}
