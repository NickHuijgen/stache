import Foundation

/// All user settings (decision 030), stored in `UserDefaults`. SwiftUI views bind to the same keys
/// with `@AppStorage`; non-view code reads them through these clamped accessors.
enum AppSettings {
    enum Key {
        static let drawerHeight = "drawerHeightFraction"
        static let drawerOpacity = "drawerOpacity"
        static let gestureThreshold = "gestureThreshold"
        static let screenMode = "drawerScreenMode"
        static let capturePaused = "capturePaused"
        static let clearHistoryOnQuit = "clearHistoryOnQuit"
        static let scratchpadFontSize = "scratchpadFontSize"
        static let notesSidebarCollapsed = "notesSidebarCollapsed"
        static let excludedBundleIDs = ExclusionList.defaultsKey
        /// `Shortcut.stored`; an empty string means off, no value means the default (decision 050).
        static let openShortcut = "openShortcut"
    }

    /// Where the drawer opens and where the top-edge gesture works.
    enum ScreenMode: String, CaseIterable, Identifiable, Sendable {
        /// Every screen; the drawer opens on the screen under the pointer.
        case pointer
        /// Only the main screen (the one with the menu bar in Displays settings).
        case main

        var id: String { rawValue }
        var title: String {
            switch self {
            case .pointer: "Screen with pointer"
            case .main: "Main screen"
            }
        }
    }

    static let defaultDrawerHeight = 0.4
    static let drawerHeightRange: ClosedRange<Double> = 0.25...0.7

    /// How strongly the window background colour covers the frosted material (decision 043).
    /// 0 = fully frosted; the drawer never becomes fully opaque.
    static let defaultDrawerOpacity = 0.35
    static let drawerOpacityRange: ClosedRange<Double> = 0...0.8

    /// Points of scroll needed within 150 ms. Lower = more sensitive.
    static let defaultGestureThreshold = 30.0
    static let gestureThresholdRange: ClosedRange<Double> = 12...80

    static let defaultFontSize = 14.0
    static let fontSizeRange: ClosedRange<Double> = 11...24

    static func drawerHeight(_ defaults: UserDefaults = .standard) -> Double {
        double(Key.drawerHeight, default: defaultDrawerHeight, range: drawerHeightRange, defaults)
    }

    static func drawerOpacity(_ defaults: UserDefaults = .standard) -> Double {
        double(Key.drawerOpacity, default: defaultDrawerOpacity, range: drawerOpacityRange, defaults)
    }

    static func gestureThreshold(_ defaults: UserDefaults = .standard) -> Double {
        double(Key.gestureThreshold, default: defaultGestureThreshold, range: gestureThresholdRange, defaults)
    }

    static func scratchpadFontSize(_ defaults: UserDefaults = .standard) -> Double {
        double(Key.scratchpadFontSize, default: defaultFontSize, range: fontSizeRange, defaults)
    }

    static func screenMode(_ defaults: UserDefaults = .standard) -> ScreenMode {
        defaults.string(forKey: Key.screenMode).flatMap(ScreenMode.init(rawValue:)) ?? .pointer
    }

    static func capturePaused(_ defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: Key.capturePaused)
    }

    static func setCapturePaused(_ paused: Bool, _ defaults: UserDefaults = .standard) {
        defaults.set(paused, forKey: Key.capturePaused)
    }

    static func notesSidebarCollapsed(_ defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: Key.notesSidebarCollapsed)
    }

    static func setNotesSidebarCollapsed(_ collapsed: Bool, _ defaults: UserDefaults = .standard) {
        defaults.set(collapsed, forKey: Key.notesSidebarCollapsed)
    }

    /// The shortcut that opens the drawer, or nil when it's turned off (decision 050).
    static func openShortcut(_ defaults: UserDefaults = .standard) -> Shortcut? {
        openShortcut(stored: defaults.string(forKey: Key.openShortcut))
    }

    /// No value means the default; an empty or invalid one means off.
    static func openShortcut(stored: String?) -> Shortcut? {
        guard let stored else { return .defaultOpen }
        return Shortcut(stored: stored)
    }

    static func setOpenShortcut(_ shortcut: Shortcut?, _ defaults: UserDefaults = .standard) {
        defaults.set(shortcut?.stored ?? "", forKey: Key.openShortcut)
    }

    static func clearHistoryOnQuit(_ defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: Key.clearHistoryOnQuit)
    }

    /// The UI shows "sensitivity" (higher = triggers sooner); storage keeps the threshold.
    /// This maps one to the other symmetrically within `gestureThresholdRange`.
    static func sensitivity(forThreshold threshold: Double) -> Double {
        gestureThresholdRange.upperBound + gestureThresholdRange.lowerBound - threshold
    }

    static func threshold(forSensitivity sensitivity: Double) -> Double {
        Self.sensitivity(forThreshold: sensitivity)
    }

    private static func double(
        _ key: String, default value: Double, range: ClosedRange<Double>, _ defaults: UserDefaults
    ) -> Double {
        guard let stored = defaults.object(forKey: key) as? Double, stored.isFinite else { return value }
        return min(max(stored, range.lowerBound), range.upperBound)
    }
}
