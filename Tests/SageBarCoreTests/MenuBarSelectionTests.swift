import XCTest
@testable import SageBarCore

final class MenuBarSelectionTests: XCTestCase {
    private let everyProvider = Set(Provider.allCases)

    func testWithoutASavedChoiceEveryEnabledProviderIsIncluded() {
        XCTAssertEqual(MenuBarSelection(saved: nil, enabled: everyProvider).providers, [.claude, .codex, .grok, .antigravity])
        XCTAssertEqual(MenuBarSelection(saved: nil, enabled: [.grok, .codex]).providers, [.codex, .grok])
    }

    func testSavedChoiceSurvivesARoundTripInProviderOrder() {
        var selection = MenuBarSelection(saved: nil, enabled: everyProvider)
        selection.exclude(.codex)
        XCTAssertEqual(selection.savedValue, ["claude", "grok", "antigravity"])
        XCTAssertEqual(MenuBarSelection(saved: selection.savedValue, enabled: everyProvider), selection)
        XCTAssertEqual(MenuBarSelection(saved: ["grok", "claude"], enabled: everyProvider).providers, [.claude, .grok])
    }

    func testSavedChoiceIgnoresUnknownAndDisabledProviders() {
        XCTAssertEqual(MenuBarSelection(saved: ["retired", "claude", "grok"], enabled: [.codex, .grok]).providers, [.grok])
    }

    func testSavedChoiceWithNothingEnabledFallsBackToFirstEnabledProvider() {
        XCTAssertEqual(MenuBarSelection(saved: ["claude"], enabled: [.grok, .codex]).providers, [.codex])
        XCTAssertEqual(MenuBarSelection(saved: [], enabled: everyProvider).providers, [.claude])
    }

    func testChoicesSavedBeforeAntigravityExistedStayUnchanged() {
        XCTAssertEqual(MenuBarSelection(saved: ["claude", "grok"], enabled: [.claude, .codex, .grok]).providers, [.claude, .grok])
        XCTAssertEqual(MenuBarSelection(saved: ["claude"], enabled: everyProvider).providers, [.claude])
    }

    func testExcludedProviderCanBeIncludedAgain() {
        var selection = MenuBarSelection(saved: ["codex"], enabled: everyProvider)
        selection.include(.claude)
        XCTAssertEqual(selection.providers, [.claude, .codex])
    }

    func testLastProviderCannotBeExcluded() {
        var selection = MenuBarSelection(saved: ["codex"], enabled: everyProvider)
        XCTAssertTrue(selection.isLast(.codex))
        XCTAssertFalse(selection.isLast(.claude))
        selection.exclude(.codex)
        XCTAssertEqual(selection.providers, [.codex])
    }

    func testDisablingAProviderKeepsTheRestOfTheChoice() {
        var selection = MenuBarSelection(saved: ["claude", "grok"], enabled: everyProvider)
        selection.providerDisabled(.claude, remaining: [.codex, .grok])
        XCTAssertEqual(selection.providers, [.grok])
    }

    func testDisablingTheOnlySelectedProviderSelectsFirstRemaining() {
        var selection = MenuBarSelection(saved: ["claude"], enabled: everyProvider)
        selection.providerDisabled(.claude, remaining: [.grok, .codex])
        XCTAssertEqual(selection.providers, [.codex])
    }

    func testReenablingAnExcludedProviderIncludesIt() {
        var selection = MenuBarSelection(saved: ["claude", "codex"], enabled: everyProvider)
        selection.providerDisabled(.grok, remaining: [.claude, .codex])
        selection.include(.grok)
        XCTAssertEqual(selection.providers, [.claude, .codex, .grok])
    }
}
