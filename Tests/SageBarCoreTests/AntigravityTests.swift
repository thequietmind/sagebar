import Foundation
import XCTest
@testable import SageBarCore

final class AntigravityTests: XCTestCase {
    func testSampleShowsEveryLimitWithFiveHourBeforeWeekly() throws {
        let now = Date(timeIntervalSince1970: 10000)
        let snapshot = try UsageParser.antigravity(sample, now: now)
        XCTAssertEqual(snapshot.limits.map(\.title), ["Gemini 5-hour", "Gemini weekly", "Claude/GPT 5-hour", "Claude/GPT weekly"])
        for (limit, expected) in zip(snapshot.limits, [8.84, 74.86, 0, 0]) {
            XCTAssertEqual(limit.usedPercent, expected, accuracy: 1e-9, limit.title)
        }
        XCTAssertEqual(snapshot.limits.map(\.roundedPercent), [9, 75, 0, 0])
        XCTAssertEqual(snapshot.fetchedAt, now)
    }

    func testMissingResetTimeIsAccepted() throws {
        let limits = try UsageParser.antigravity(sample).limits
        let reset = ISO8601DateFormatter().date(from: "2026-12-25T02:34:02Z")
        XCTAssertEqual(limits[0].resetsAt, reset)
        XCTAssertNil(limits[2].resetsAt)
        XCTAssertEqual(limits[2].resetDescription(), "Not used yet")

        let used = try UsageParser.antigravity(response(groups: group("Gemini Models", bucket("5h", fraction: "0.5")))).limits
        XCTAssertEqual(used[0].resetDescription(), "Reset time unavailable")
    }

    func testUnfamiliarGroupsAndWindowsKeepTheirNamesAfterFamiliarOnes() throws {
        let snapshot = try UsageParser.antigravity(response(groups:
            group("Partner Models", bucket("monthly", name: "Monthly Limit", fraction: "0.4"), bucket("5h", fraction: "0.3")),
            group("Claude and GPT models", bucket("weekly", fraction: "0.7")),
            group("Gemini Models", bucket("daily", name: "Daily Limit", fraction: "0.6"), bucket("weekly", fraction: "0.9"), bucket("5h", fraction: "0.8"))
        ))
        XCTAssertEqual(snapshot.limits.map(\.title), [
            "Claude/GPT weekly", "Gemini 5-hour", "Gemini weekly", "Gemini Daily Limit",
            "Partner Models 5-hour", "Partner Models Monthly Limit"
        ])
        XCTAssertEqual(snapshot.limits.map(\.roundedPercent), [30, 20, 10, 40, 70, 60])
    }

    func testRepeatedWindowsStayDistinctLimits() throws {
        let limits = try UsageParser.antigravity(response(groups:
            group("Partner Models", bucket("5h", fraction: "0.4"), bucket("5h", fraction: "0.3"))
        )).limits
        XCTAssertEqual(limits.count, 2)
        XCTAssertEqual(Set(limits.map(\.id)).count, 2)
    }

    func testMissingOrNonnumericFractionFailsTheWholeReading() {
        let valid = bucket("5h", fraction: "0.9")
        for fraction in [nil, "null", #""0.5""#, "true", "{}"] {
            assertUnavailable(response(groups: group("Gemini Models", valid, bucket("weekly", fraction: fraction))),
                              "fraction \(fraction ?? "missing")")
        }
    }

    func testStatusOtherThanSuccessFails() {
        let groups = group("Gemini Models", bucket("5h", fraction: "0.9"))
        assertUnavailable(response(status: #""ERROR""#, groups: groups), "error status")
        assertUnavailable(response(status: "null", groups: groups), "null status")
        assertUnavailable(Data(#"{"status":"ERROR"}"#.utf8), "error status without data")
    }

    func testResponseWithoutLimitsFails() {
        assertUnavailable(response(groups: ""), "no groups")
        assertUnavailable(response(groups: group("Gemini Models"), group("Claude and GPT models")), "empty groups")
        assertUnavailable(Data(#"{"status":"SUCCESS"}"#.utf8), "no data")
        assertUnavailable(Data(), "no output")
        assertUnavailable(Data("not json".utf8), "not JSON")
    }

    func testFailuresHaveDistinctMessages() {
        let errors: [UsageError] = [.antigravityMissing, .antigravityUnavailable, .antigravityTimedOut]
        XCTAssertEqual(Set(errors.compactMap(\.errorDescription)).count, errors.count)
    }

    func testMenuBarShowsTheMostUsedAntigravityLimit() throws {
        let limits = try UsageParser.antigravity(sample).limits
        XCTAssertEqual(Provider.antigravity.menuBarLimit(in: limits)?.title, "Gemini weekly")
        XCTAssertNil(Provider.antigravity.menuBarLimit(in: []))
    }

    func testMenuBarComparesUnroundedPercentages() {
        let limits = [limit("first", 74.6), limit("second", 75.4), limit("third", 75.3)]
        XCTAssertEqual(Provider.antigravity.menuBarLimit(in: limits)?.id, "second")
    }

    func testMenuBarTiesGoToTheFirstLimitInDropdownOrder() {
        let limits = [limit("first", 10), limit("second", 60), limit("third", 60)]
        XCTAssertEqual(Provider.antigravity.menuBarLimit(in: limits)?.id, "second")
        XCTAssertEqual(Provider.antigravity.menuBarLimit(in: [limit("first", 0), limit("second", 0)])?.id, "first")
    }

    func testMenuBarKeepsTheFirstLimitForOtherProviders() {
        let limits = [limit("first", 10), limit("second", 60)]
        for provider in [Provider.claude, .codex, .grok] {
            XCTAssertEqual(provider.menuBarLimit(in: limits)?.id, "first", provider.name)
            XCTAssertNil(provider.menuBarLimit(in: []), provider.name)
        }
    }

    private func limit(_ id: String, _ usedPercent: Double) -> UsageLimit {
        UsageLimit(id: id, title: id, usedPercent: usedPercent, resetsAt: nil)
    }

    private let sample = Data(#"""
    {"status":"SUCCESS","response":"Usage text","command":{"name":"usage","data":{"groups":[
      {"name":"Gemini Models","buckets":[
        {"id":"gemini-weekly","name":"Weekly Limit Remaining","window":"weekly","remaining_fraction":0.2514,"reset_time":"2026-12-29T15:48:20Z"},
        {"id":"gemini-5h","name":"Five Hour Limit Remaining","window":"5h","remaining_fraction":0.9116,"reset_time":"2026-12-25T02:34:02Z"}]},
      {"name":"Claude and GPT models","buckets":[
        {"id":"3p-weekly","name":"Weekly Limit Remaining","window":"weekly","remaining_fraction":1},
        {"id":"3p-5h","name":"Five Hour Limit Remaining","window":"5h","remaining_fraction":1}]}]}}}
    """#.utf8)

    private func response(status: String = #""SUCCESS""#, groups: String...) -> Data {
        Data(#"{"status":\#(status),"command":{"name":"usage","data":{"groups":[\#(groups.joined(separator: ","))]}}}"#.utf8)
    }

    private func group(_ name: String, _ buckets: String...) -> String {
        #"{"name":"\#(name)","buckets":[\#(buckets.joined(separator: ","))]}"#
    }

    private func bucket(_ window: String, name: String = "Limit Remaining", fraction: String?) -> String {
        let fraction = fraction.map { #","remaining_fraction":\#($0)"# } ?? ""
        return #"{"id":"\#(window)","name":"\#(name)","window":"\#(window)"\#(fraction)}"#
    }

    private func assertUnavailable(_ data: Data, _ name: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertThrowsError(try UsageParser.antigravity(data), name, file: file, line: line) { error in
            guard case UsageError.antigravityUnavailable = error else {
                return XCTFail("\(name): unexpected \(error)", file: file, line: line)
            }
        }
    }
}
