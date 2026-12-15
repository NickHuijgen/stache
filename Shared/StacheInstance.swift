import AppKit

/// Which copy of Stache this is: the real one, or the review copy that reviewer agents test
/// (decision 047). The review copy is the same code built with another bundle ID
/// (`scripts/review/review-app.sh build`). It keeps its own data folder, settings and clipboard,
/// so testing it never touches the user's Stache.
enum StacheInstance {
    static let appBundleID = "app.stache.Stache"
    static let reviewBundleID = "app.stache.Stache.review"

    /// The app knows from its bundle ID. The `stache` command can't: it is pointed at the review
    /// copy with `STACHE_INSTANCE=review`.
    static let isReview: Bool =
        Bundle.main.bundleIdentifier == reviewBundleID
            || ProcessInfo.processInfo.environment["STACHE_INSTANCE"] == "review"

    static var bundleID: String { isReview ? reviewBundleID : appBundleID }

    /// `~/Library/Application Support/<this>`.
    static var supportFolderName: String { isReview ? "Stache Review" : "Stache" }

    /// The clipboard Stache watches and writes. The review copy uses a private pasteboard, so the
    /// user's Stache never records what a reviewer copies, and the reviewer never sees the user's clipboard.
    static var pasteboard: NSPasteboard {
        isReview ? NSPasteboard(name: NSPasteboard.Name("app.stache.review.clipboard")) : .general
    }
}
