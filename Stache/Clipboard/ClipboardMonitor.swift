import AppKit
import Observation

/// Pasteboard privacy state (decision 019), mapped from `NSPasteboard.AccessBehavior`.
enum ClipboardAccess: Equatable, Sendable {
    /// "Always allow": capture normally.
    case allowed
    /// `.default`: Stache has never triggered an access alert, so it is not yet listed in System Settings.
    case notDetermined
    /// `.ask`: every programmatic read would show an alert.
    case ask
    /// `.alwaysDeny`.
    case denied

    init(_ behavior: NSPasteboard.AccessBehavior) {
        switch behavior {
        case .alwaysAllow: self = .allowed
        case .alwaysDeny: self = .denied
        case .ask: self = .ask
        default: self = .notDetermined
        }
    }
}

/// Polls the general pasteboard's `changeCount` every 0.5 s and stores new text clips.
/// Contents are only read when the count changed and only while access is "always allow",
/// so Stache never triggers a stream of privacy alerts.
@Observable
@MainActor
final class ClipboardMonitor {
    nonisolated static let pollInterval: TimeInterval = 0.5
    nonisolated static let pollTolerance: TimeInterval = 0.25
    nonisolated static let settingsURL = URL(
        string: "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_Pasteboard"
    )!

    private(set) var access: ClipboardAccess = .notDetermined

    @ObservationIgnored private let pasteboard: any PasteboardReading
    @ObservationIgnored private let store: ClipStore
    @ObservationIgnored private let frontmostBundleID: @MainActor () -> String?
    @ObservationIgnored private let excludedBundleIDs: @MainActor () -> Set<String>
    @ObservationIgnored private let isPaused: @MainActor () -> Bool
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var lastChangeCount: Int

    init(
        store: ClipStore,
        pasteboard: any PasteboardReading = StacheInstance.pasteboard,
        frontmostBundleID: @escaping @MainActor () -> String? = {
            NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        },
        excludedBundleIDs: @escaping @MainActor () -> Set<String> = { ExclusionList.current() },
        isPaused: @escaping @MainActor () -> Bool = { AppSettings.capturePaused() },
        defaults: UserDefaults = .standard
    ) {
        self.isPaused = isPaused
        self.defaults = defaults
        self.store = store
        self.pasteboard = pasteboard
        self.frontmostBundleID = frontmostBundleID
        self.excludedBundleIDs = excludedBundleIDs
        // Don't import whatever was on the pasteboard before launch.
        self.lastChangeCount = pasteboard.changeCount
        restoreCurrent()
    }

    // MARK: - Current clip

    private static let currentIDKey = "currentClipID"
    private static let currentChangeCountKey = "currentClipChangeCount"

    /// After a relaunch the clipboard may still hold the same clip. `changeCount` proves it
    /// hasn't changed in between, without reading the contents.
    private func restoreCurrent() {
        guard defaults.object(forKey: Self.currentChangeCountKey) as? Int == pasteboard.changeCount,
              let raw = defaults.string(forKey: Self.currentIDKey), let id = UUID(uuidString: raw)
        else { return }
        store.setCurrent(id)
    }

    private func rememberCurrent() {
        defaults.set(store.currentID?.uuidString, forKey: Self.currentIDKey)
        defaults.set(pasteboard.changeCount, forKey: Self.currentChangeCountKey)
    }

    /// Call right after Stache writes `clipID`'s content to the pasteboard: the write is not
    /// read back, and that clip becomes the current one.
    func didWrite(clipID: Clip.ID) {
        lastChangeCount = pasteboard.changeCount
        store.setCurrent(clipID)
        rememberCurrent()
    }

    var isPolling: Bool { timer != nil }

    /// Re-reads the access behaviour and starts or stops polling.
    /// Called on launch and whenever the drawer opens.
    func refreshAccess() {
        access = ClipboardAccess(pasteboard.accessBehavior)
        if access == .allowed {
            startPolling()
        } else {
            stopPolling()
        }
    }

    /// User-initiated from the onboarding card while `.notDetermined`: one read, which makes
    /// macOS show its alert once and list Stache in System Settings (state becomes `.ask`).
    func requestAccess() {
        _ = pasteboard.typeIdentifiers
        _ = pasteboard.readString()
        lastChangeCount = pasteboard.changeCount
        refreshAccess()
    }

    func openPrivacySettings() {
        NSWorkspace.shared.open(Self.settingsURL)
    }

    /// Call right after Stache writes to the pasteboard, so its own write is never read back.
    func ignoreCurrentChange() {
        lastChangeCount = pasteboard.changeCount
    }

    private func startPolling() {
        guard timer == nil else { return }
        lastChangeCount = pasteboard.changeCount
        let timer = Timer(timeInterval: Self.pollInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { _ = self?.checkForChanges() }
        }
        timer.tolerance = Self.pollTolerance
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func stopPolling() {
        timer?.invalidate()
        timer = nil
    }

    /// One poll tick. Returns the filter decision when the pasteboard changed (for tests).
    @discardableResult
    func checkForChanges() -> ClipboardFilter.Decision? {
        let count = pasteboard.changeCount
        guard count != lastChangeCount else { return nil }
        lastChangeCount = count
        // While paused, keep tracking changeCount (so nothing copied meanwhile is imported
        // on resume) but never read contents.
        guard !isPaused() else {
            store.setCurrent(nil)
            rememberCurrent()
            return .skip(.paused)
        }

        let source = frontmostBundleID()
        let decision = ClipboardFilter.evaluate(
            types: pasteboard.typeIdentifiers,
            frontmostBundleID: source,
            excludedBundleIDs: excludedBundleIDs(),
            readPlain: { pasteboard.readString() },
            readRTF: { pasteboard.readRTF() },
            // Image data is only read when images are enabled and every skip rule passed.
            readData: { [store] type in store.images == nil ? nil : pasteboard.readData(forType: type) }
        )
        switch decision {
        case let .capture(plain, rtf):
            let clip = store.add(plain: plain, rtf: rtf, sourceAppBundleID: source)
            store.setCurrent(clip.id)
        case let .captureImage(data):
            // Stored off the main actor; until then nothing is "current".
            store.setCurrent(nil)
            captureImage(data, source: source, changeCount: count)
        case .skip(.ownWrite):
            break
        case .skip:
            // The clipboard now holds something Stache didn't store (password, excluded app, ...).
            store.setCurrent(nil)
        }
        rememberCurrent()
        return decision
    }

    // MARK: - Images

    @ObservationIgnored private var imageTask: Task<Void, Never>?

    private func captureImage(_ data: Data, source: String?, changeCount: Int) {
        let previous = imageTask
        imageTask = Task { [weak self, store] in
            await previous?.value
            guard let clip = await store.addImage(data, sourceAppBundleID: source) else { return }
            // Only current if nothing else was copied while the image was being stored.
            guard let self, self.pasteboard.changeCount == changeCount else { return }
            store.setCurrent(clip.id)
            self.rememberCurrent()
        }
    }

    /// Waits until captured images are stored (tests).
    func settleImageCapture() async {
        await imageTask?.value
    }
}
