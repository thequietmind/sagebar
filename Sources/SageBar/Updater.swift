import AppKit
import Combine
import SageBarCore
import Sparkle

/// Sparkle's standard updater, or an inactive stand-in that makes no requests and disables the Updates controls.
/// The feed URL, daily automatic checks, and the ban on automatic downloads come from Info.plist (Scripts/build-app.sh).
@MainActor
final class AppUpdater: NSObject, ObservableObject {
    @Published private(set) var reminder = UpdateReminder()
    @Published private(set) var canCheckForUpdates = false
    private var controller: SPUStandardUpdaterController?

    /// An inactive updater.
    override init() {
        super.init()
    }

    /// Starts Sparkle when this process is an app bundle with a public key and isn't in demo mode.
    convenience init(demo: Bool) {
        self.init()
        let publicKey = Bundle.main.object(forInfoDictionaryKey: "SUPublicEDKey") as? String
        guard UpdaterEligibility.canStart(bundleURL: Bundle.main.bundleURL, publicKey: publicKey, isDemo: demo) else { return }
        let controller = SPUStandardUpdaterController(startingUpdater: false, updaterDelegate: self, userDriverDelegate: self)
        self.controller = controller
        controller.updater.publisher(for: \.canCheckForUpdates).assign(to: &$canCheckForUpdates)
        controller.startUpdater()
    }

    var isActive: Bool { controller != nil }

    /// Sparkle persists this in SageBar's user defaults.
    var automaticallyChecks: Bool {
        get { controller?.updater.automaticallyChecksForUpdates ?? false }
        set {
            objectWillChange.send()
            controller?.updater.automaticallyChecksForUpdates = newValue
        }
    }

    /// A user-initiated check, which also brings an update a scheduled check found forward in Sparkle's dialog.
    func checkForUpdates() {
        guard let controller else { return }
        NSApp.activate(ignoringOtherApps: true)
        controller.checkForUpdates(nil)
    }
}

extension AppUpdater: SPUUpdaterDelegate {
    /// Sends no system profile. SageBar also leaves Sparkle's profile setting alone and adds no feed parameters;
    /// Tests/SageBarCoreTests/UpdatePrivacyTests.swift guards all three.
    func allowedSystemProfileKeys(for updater: SPUUpdater) -> [String]? {
        []
    }
}

/// Scheduled finds become a dashboard reminder instead of a dialog, so a background check never takes focus.
/// Sparkle calls this delegate on the main thread, but its protocol isn't annotated as main-actor isolated.
extension AppUpdater: @preconcurrency SPUStandardUserDriverDelegate {
    var supportsGentleScheduledUpdateReminders: Bool { true }

    func standardUserDriverShouldHandleShowingScheduledUpdate(_ update: SUAppcastItem, andInImmediateFocus immediateFocus: Bool) -> Bool {
        false
    }

    func standardUserDriverWillHandleShowingUpdate(_ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem, state: SPUUserUpdateState) {
        reminder.updateWillShow(version: update.displayVersionString, shownByUpdater: handleShowingUpdate)
    }

    func standardUserDriverWillFinishUpdateSession() {
        reminder.sessionWillFinish()
    }
}
