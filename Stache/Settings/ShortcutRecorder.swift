import AppKit
import SwiftUI

/// Records the shortcut that opens the drawer (decision 050): click, then press a combination.
/// Esc cancels. The × turns the shortcut off; the arrow puts the default back.
struct ShortcutRecorder: View {
    @AppStorage(AppSettings.Key.openShortcut) private var stored: String?
    @State private var recording = false
    @State private var hint: String?
    @State private var monitor: Any?

    private var shortcut: Shortcut? { AppSettings.openShortcut() }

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

            if shortcut != nil && !recording {
                Button { AppSettings.setOpenShortcut(nil) } label: { Image(systemName: "xmark.circle.fill") }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .help("Turn the shortcut off")
                    .accessibilityLabel("Turn the shortcut off")
            }
            if shortcut != .defaultOpen && !recording {
                Button { AppSettings.setOpenShortcut(.defaultOpen) } label: { Image(systemName: "arrow.uturn.backward.circle.fill") }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .help("Use the default, \(Shortcut.defaultOpen.displayName())")
                    .accessibilityLabel("Use the default shortcut")
            }
        }
        .frame(width: SettingsLayout.controlWidth, alignment: .trailing)
        .onDisappear(perform: stopRecording)
        // Re-read the shortcut when the setting changes.
        .id(stored)
    }

    private var label: String {
        if recording { return hint ?? "Type shortcut…" }
        return shortcut?.displayName() ?? "Off"
    }

    private func toggleRecording() {
        recording ? stopRecording() : startRecording()
    }

    private func startRecording() {
        recording = true
        hint = nil
        OpenShortcut.shared.setSuspended(true)
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { event in
            MainActor.assumeIsolated { handle(event) }
            return nil // nothing typed while recording reaches the window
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
        guard recording else { return }
        recording = false
        hint = nil
        OpenShortcut.shared.setSuspended(false)
    }
}
