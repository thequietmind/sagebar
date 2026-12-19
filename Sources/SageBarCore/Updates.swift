import Foundation

public enum UpdaterEligibility {
    /// Sparkle starts only in an app bundle signed for updates and outside demo mode. Otherwise SageBar makes no update
    /// request and shows no updater error; Sparkle would fail without a public key, and `swift run` has no bundle.
    public static func canStart(bundleURL: URL, publicKey: String?, isDemo: Bool) -> Bool {
        guard !isDemo, bundleURL.pathExtension == "app" else { return false }
        return publicKey?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
    }
}

/// The dashboard's "Update available" reminder for an update found by a scheduled check.
public struct UpdateReminder: Equatable, Sendable {
    public private(set) var version: String?

    public init() {}

    /// Updates that Sparkle shows itself, such as those a user-initiated check finds, already have its dialog.
    public mutating func updateWillShow(version: String, shownByUpdater: Bool) {
        guard !shownByUpdater else { return }
        self.version = version
    }

    /// Installing, skipping, or dismissing the update ends Sparkle's session; opening its dialog does not.
    public mutating func sessionWillFinish() {
        version = nil
    }
}
