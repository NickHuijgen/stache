import AppKit

/// Display names of installed apps ("Safari", "Visual Studio Code"), cached per bundle ID so
/// clipboard search can match a clip's source app without hitting Launch Services on each keystroke.
@MainActor
enum AppNames {
    private static var cache: [String: String?] = [:]

    /// The app's display name, or `nil` when no app with this bundle ID is installed.
    static func displayName(for bundleID: String) -> String? {
        if let cached = cache[bundleID] { return cached }
        let name = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID).map {
            FileManager.default.displayName(atPath: $0.path(percentEncoded: false))
                .replacing(/\.app$/, with: "")
        }
        cache[bundleID] = name
        return name
    }
}
