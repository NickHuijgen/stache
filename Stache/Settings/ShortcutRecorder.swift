import AppKit
import SwiftUI

/// Records the shortcut that opens the drawer (decision 050): click, then press a combination.
/// Esc cancels. The × turns the shortcut off; the arrow puts the default back.
///
/// Recording only listens to keys in the Settings window, and stops when that window closes or
/// loses focus: the window is kept, not released, so `onDisappear` alone never fires on close.
struct ShortcutRecorder: View {
    @AppStorage(AppSettings.Key.openShortcut) private var stored: String?
    @State private var recording = false
    @State private var hint: String?
    @State private var monitor: Any?
    @State private var windowObservers: [NSObjectProtocol] = []

    /// Read from `stored`, so the view redraws when the setting changes.
    private var shortcut: Shortcut? { AppSettings.openShortcut(stored: stored) }

    var body: some View {
        HStack(spacing: 6) {
            Button(action: toggleRecording) {
                Text(label)
                    .foregroundStyle(recording || shortcut == nil ? .secondary : .primary)
                    .frame(minWidth: 120)
            }
            .help(recording ? "Press the new shortcut, or Esc to cancel" : "Click to change the shortcut")
            .accessibilityLabel("Open Stache shortcut")
            .accessibilityValue(label)

            // Always both, disabled when they don't apply, so the recorder doesn't move.
            Button { AppSettings.setOpenShortcut(nil) } label: { Image(systemName: "xmark.circle.fill") }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .disabled(shortcut == nil || recording)
                .help("Turn the shortcut off")
                .accessibilityLabel("Turn the shortcut off")
            Button { AppSettings.setOpenShortcut(.defaultOpen) } label: { Image(systemName: "arrow.uturn.backward.circle.fill") }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .disabled(shortcut == .defaultOpen || recording)
                .help("Use the default, \(Shortcut.defaultOpen.displayName())")
                .accessibilityLabel("Use the default shortcut")
        }
        .frame(width: SettingsLayout.controlWidth, alignment: .trailing)
        .onDisappear(perform: stopRecording)
    }

    private var label: String {
        if recording { return hint ?? "Type shortcut…" }
        return shortcut?.displayName() ?? "Off"
    }

    private func toggleRecording() {
        recording ? stopRecording() : startRecording()
    }

    private func startRecording() {
        // The click that started recording came from the Settings window, so it's the key window.
        guard let window = NSApp.keyWindow else { return }
        recording = true
        hint = nil
        OpenShortcut.shared.setSuspended(true)
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { event in
            // Keys for other windows (the drawer) pass through untouched.
            guard event.window === window else { return event }
            MainActor.assumeIsolated { handle(event) }
            return nil // nothing typed while recording reaches the window
        }
        let center = NotificationCenter.default
        windowObservers = [NSWindow.willCloseNotification, NSWindow.didResignKeyNotification].map { name in
            center.addObserver(forName: name, object: window, queue: .main) { _ in
                MainActor.assumeIsolated { stopRecording() }
            }
        }
    }

    private func handle(_ event: NSEvent) {
        let candidate = Shortcut(keyCode: event.keyCode, modifiers: event.modifierFlags)
        if Int(event.keyCode) == 53 /* Esc */ && candidate.modifiers.isEmpty {
            stopRecording()
            return
        }
        if let problem = Shortcut.check(candidate) {
            hint = problem.message
            return
        }
        AppSettings.setOpenShortcut(candidate)
        stopRecording()
    }

    private func stopRecording() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        windowObservers.forEach(NotificationCenter.default.removeObserver)
        windowObservers = []
        guard recording else { return }
        recording = false
        hint = nil
        OpenShortcut.shared.setSuspended(false)
    }
}
