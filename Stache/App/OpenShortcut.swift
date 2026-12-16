import AppKit
import Carbon.HIToolbox
import Observation

/// The global shortcut that opens and closes the drawer from any app (decision 050).
///
/// Carbon's `RegisterEventHotKey`: macOS delivers only this one combination to Stache, so it needs
/// no Accessibility or Input Monitoring permission and costs nothing while idle. The review copy
/// never starts it, so it can't take the user's shortcut (decision 047).
@MainActor @Observable
final class OpenShortcut {
    static let shared = OpenShortcut()

    /// Set when the current shortcut couldn't be registered.
    private(set) var problem: String?

    @ObservationIgnored private var action: (@MainActor () -> Void)?
    @ObservationIgnored private var hotKey: EventHotKeyRef?
    @ObservationIgnored private var handler: EventHandlerRef?
    @ObservationIgnored private var registered: Shortcut?
    @ObservationIgnored private var suspended = false
    @ObservationIgnored private var defaultsObserver: NSObjectProtocol?

    private init() {}

    /// Starts listening for the shortcut in the settings, and follows changes to it.
    func start(action: @escaping @MainActor () -> Void) {
        self.action = action
        installHandler()
        defaultsObserver = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification, object: nil, queue: .main
        ) { _ in
            MainActor.assumeIsolated { OpenShortcut.shared.update() }
        }
        update()
    }

    /// While the settings recorder listens, the current shortcut must reach it as an ordinary key.
    func setSuspended(_ suspended: Bool) {
        self.suspended = suspended
        update()
    }

    private func update() {
        guard action != nil else { return }
        let wanted = suspended ? nil : AppSettings.openShortcut()
        guard wanted != registered else { return }
        unregister()
        guard let wanted else {
            problem = nil
            return
        }
        var ref: EventHotKeyRef?
        let id = EventHotKeyID(signature: OSType(0x5354_4348) /* "STCH" */, id: 1)
        let status = RegisterEventHotKey(UInt32(wanted.keyCode), wanted.carbonModifiers, id,
                                         GetApplicationEventTarget(), 0, &ref)
        if status == noErr, let ref {
            hotKey = ref
            registered = wanted
            problem = nil
        } else {
            registered = wanted // don't retry on every defaults change
            problem = "Couldn't use \(wanted.displayName()): another app may have taken it."
        }
    }

    private func unregister() {
        if let hotKey { UnregisterEventHotKey(hotKey) }
        hotKey = nil
        registered = nil
    }

    private func installHandler() {
        guard handler == nil else { return }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
            // Carbon calls this on the main thread.
            MainActor.assumeIsolated { OpenShortcut.shared.action?() }
            return noErr
        }, 1, &spec, nil, &handler)
    }
}
