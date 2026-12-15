import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var drawerController: DrawerController?
    private var statusItemController: StatusItemController?
    private var edgeGestureMonitor: EdgeGestureMonitor?
    private let clipStore = ClipStore(images: ImageFileStore(directory: ImageFileStore.defaultDirectory))
    private lazy var clipboardMonitor = StacheInstance.isReview
        // The review copy's clips come from the reviewer, not from the user's frontmost app (decision 047).
        ? ClipboardMonitor(store: clipStore, frontmostBundleID: { nil })
        : ClipboardMonitor(store: clipStore)
    private var notes: NotesLibrary?
    private var clipboardInbox: ClipboardInbox?
    private var settingsWindow: SettingsWindowController?
    private var reviewAutomation: ReviewAutomation?

    /// Unit tests run hosted in the app; don't touch the real pasteboard, history or scratchpad files then.
    private var isRunningTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard !isRunningTests else { return }

        let monitor = clipboardMonitor
        let notes = NotesLibrary()
        self.notes = notes
        Task { await notes.load() }

        let editSession = ClipEditSession(store: clipStore) { text, clipID in
            ClipboardWriter.copyPlain(text)
            monitor.didWrite(clipID: clipID)
        }
        let drawer = DrawerController(
            content: DrawerView()
                .environment(clipStore)
                .environment(monitor)
                .environment(editSession)
                .environment(notes)
        )
        drawer.onShow = { monitor.refreshAccess() }
        drawer.onHide = {
            editSession.end()
            notes.showsMarkdownHelp = false
            Task { await notes.save() }
        }
        drawer.onKeyDown = { event in
            guard let command = NotesKeyCommand(event: event) else { return false }
            switch command {
            case .newNote: notes.createNote()
            case .nextNote: notes.selectNext()
            case .previousNote: notes.selectPrevious()
            case .toggleSidebar: AppSettings.setNotesSidebarCollapsed(!AppSettings.notesSidebarCollapsed())
            case .toggleMarkdownHelp: notes.showsMarkdownHelp.toggle()
            }
            return true
        }
        // Esc closes the markdown help before it closes the drawer (decision 049).
        drawer.onEscape = {
            guard notes.showsMarkdownHelp else { return false }
            notes.showsMarkdownHelp = false
            return true
        }
        drawerController = drawer
        let store = clipStore
        let settings = SettingsWindowController(clearHistory: { store.clearHistory() })
        settingsWindow = settings
        // The review copy has no menu bar icon and no top-edge gesture, so it can't get in the way of
        // the user's Stache running next to it (decision 047).
        if !StacheInstance.isReview {
            OpenShortcut.shared.start { [weak drawer] in drawer?.toggle() }
        }
        if !StacheInstance.isReview {
            let statusItem = StatusItemController(
                onToggle: { drawer.toggle() },
                onOpenSettings: {
                    drawer.hide()
                    settings.show()
                }
            )
            statusItemController = statusItem
            // Keep the menu bar icon in sync when "Pause capturing" changes in Settings.
            NotificationCenter.default.addObserver(
                forName: UserDefaults.didChangeNotification, object: nil, queue: .main
            ) { _ in
                MainActor.assumeIsolated { statusItem.updateIcon() }
            }

            let edge = EdgeGestureMonitor(drawer: drawer)
            edge.start()
            edgeGestureMonitor = edge
        }

        Task { await clipStore.load() }
        monitor.refreshAccess()
        // Text from `stache copy` (decision 046).
        let inbox = ClipboardInbox()
        inbox.start()
        clipboardInbox = inbox
        drawer.prewarm()

        // The review copy (decision 047) is a regular app with a Dock icon, so computer use can find
        // and drive it; a menu-bar-only app isn't listed there.
        if StacheInstance.isReview {
            NSApp.setActivationPolicy(.regular)
            let automation = ReviewAutomation(drawer: drawer, settings: settings)
            automation.start()
            reviewAutomation = automation
        }
        // `open -a Stache --args --settings` opens Settings directly (handy for testing).
        if CommandLine.arguments.contains("--settings") { settings.show() }
        // `open -a Stache --args --open-drawer` opens the drawer at launch (handy for checking the UI).
        if CommandLine.arguments.contains("--open-drawer") { drawer.show() }
        #if DEBUG
        if let flag = CommandLine.arguments.firstIndex(of: "--snapshot-settings"),
           CommandLine.arguments.indices.contains(flag + 1) {
            let directory = URL(filePath: CommandLine.arguments[flag + 1])
            Task { await settings.snapshotTabs(to: directory) }
        }
        #endif
    }

    /// In the review copy, opening the app again (`scripts/review/review-app.sh open`, or a click on
    /// its Dock icon) opens the drawer, so a reviewer agent can bring it back after it closes.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if StacheInstance.isReview { drawerController?.show() }
        return false
    }

    func applicationWillTerminate(_ notification: Notification) {
        guard !isRunningTests else { return }
        if AppSettings.clearHistoryOnQuit() { clipStore.clearHistory() }
        clipStore.saveSynchronously()
        notes?.saveSynchronously()
    }
}
