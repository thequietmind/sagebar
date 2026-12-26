import Foundation

/// Identity shared by the app bundle, its Keychain items, and the Codex handshake.
enum AppInfo {
    /// Matches `PRODUCT_BUNDLE_IDENTIFIER` in SageBar.xcodeproj, which supplies `CFBundleIdentifier`.
    static let identifier = "com.quietmindcreative.SageBar"
    /// The bundle's marketing version, from the VERSION file; "dev" outside an app bundle.
    static let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
}
