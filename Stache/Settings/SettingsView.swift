import SwiftUI

enum SettingsLayout {
    static let width: CGFloat = 480
    static let controlWidth: CGFloat = 200
}

// MARK: - Building blocks
//
// Hand-built grouped sections instead of `Form(.grouped)`: a grouped Form is a scroll view with
// no reliable intrinsic height, so the window couldn't size to each tab (decision 031).

/// A pane: stacked sections with standard margins. Sizes to its content.
private struct SettingsPane<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            content
        }
        .padding(.horizontal, 20)
        .padding(.top, 20)
        .padding(.bottom, 28)
        .frame(width: SettingsLayout.width, alignment: .topLeading)
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// Title, rounded box of rows, optional footnote — the look of System Settings.
private struct SettingsSection<Content: View>: View {
    var title: String?
    var footer: String?
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let title {
                Text(title)
                    .font(.headline)
                    .padding(.leading, 4)
            }
            VStack(spacing: 0) {
                Group(subviews: content) { rows in
                    ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                        if index > 0 {
                            Divider().padding(.leading, 12)
                        }
                        row
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                    }
                }
            }
            .background(.background.secondary, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.separator.opacity(0.6)))
            if let footer {
                Text(footer)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, 4)
            }
        }
    }
}

/// One row: label on the left, control on the right.
private struct SettingsRow<Control: View>: View {
    let label: String
    @ViewBuilder let control: Control

    var body: some View {
        HStack(spacing: 12) {
            Text(label)
            Spacer(minLength: 12)
            control
        }
        .frame(minHeight: 22)
    }
}

/// Slider with a value read-out, snapped to `step` without drawing tick marks.
private struct ValueSlider: View {
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let format: (Double) -> String

    var body: some View {
        HStack(spacing: 10) {
            Slider(value: Binding(
                get: { value },
                set: { value = ($0 / step).rounded() * step }
            ), in: range)
            Text(format(value))
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .frame(width: 38, alignment: .trailing)
        }
        .frame(width: SettingsLayout.controlWidth)
    }
}

// MARK: - General

struct GeneralSettings: View {
    @AppStorage(AppSettings.Key.drawerHeight) private var drawerHeight = AppSettings.defaultDrawerHeight
    @AppStorage(AppSettings.Key.drawerOpacity) private var drawerOpacity = AppSettings.defaultDrawerOpacity
    @AppStorage(AppSettings.Key.gestureThreshold) private var threshold = AppSettings.defaultGestureThreshold
    @AppStorage(AppSettings.Key.screenMode) private var screenMode = AppSettings.ScreenMode.pointer

    private let launch = LaunchAtLogin.shared
    @State private var launchError: String?

    var body: some View {
        SettingsPane {
            SettingsSection(footer: launchFootnote) {
                SettingsRow(label: "Launch at login") {
                    Toggle("", isOn: Binding(get: { launch.isOn }, set: { setLaunchAtLogin($0) }))
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.small)
                }
                if launch.needsApproval {
                    SettingsRow(label: "Needs your approval") {
                        Button("Open Login Items…") { LaunchAtLogin.openLoginItemsSettings() }
                    }
                }
            }

            SettingsSection(title: "Drawer") {
                SettingsRow(label: "Height") {
                    ValueSlider(value: $drawerHeight, range: AppSettings.drawerHeightRange, step: 0.05) {
                        $0.formatted(.percent.precision(.fractionLength(0)))
                    }
                }
                SettingsRow(label: "Opacity") {
                    ValueSlider(value: $drawerOpacity, range: AppSettings.drawerOpacityRange, step: 0.05) {
                        $0.formatted(.percent.precision(.fractionLength(0)))
                    }
                    .help("How much the drawer hides what's behind it. 0% is fully see-through frosted glass.")
                }
                SettingsRow(label: "Show on") {
                    Picker("", selection: $screenMode) {
                        ForEach(AppSettings.ScreenMode.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .fixedSize()
                }
            }

            SettingsSection(title: "Keyboard shortcut", footer: shortcutFootnote) {
                SettingsRow(label: "Open Stache") {
                    ShortcutRecorder()
                }
            }

            SettingsSection(
                title: "Top-edge swipe",
                footer: "Higher sensitivity opens and closes the drawer with a shorter swipe."
            ) {
                SettingsRow(label: "Sensitivity") {
                    HStack(spacing: 8) {
                        Image(systemName: "tortoise").foregroundStyle(.secondary)
                        Slider(value: Binding(
                            get: { AppSettings.sensitivity(forThreshold: threshold) },
                            set: { threshold = AppSettings.threshold(forSensitivity: $0.rounded()) }
                        ), in: AppSettings.gestureThresholdRange)
                        Image(systemName: "hare").foregroundStyle(.secondary)
                    }
                    .frame(width: SettingsLayout.controlWidth)
                }
            }
        }
        .onAppear { launch.refresh() }
    }

    private var shortcutFootnote: String {
        OpenShortcut.shared.problem ?? "Opens and closes the drawer from any app."
    }

    private var launchFootnote: String? {
        launchError
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        do {
            try launch.setEnabled(enabled)
            launchError = nil
        } catch {
            launchError = "Couldn't change the login item: \(error.localizedDescription)"
        }
    }
}

// MARK: - Clipboard

struct ClipboardSettings: View {
    let clearHistory: @MainActor () -> Void

    @AppStorage(AppSettings.Key.capturePaused) private var paused = false
    @AppStorage(AppSettings.Key.clearHistoryOnQuit) private var clearOnQuit = false
    @State private var confirmClear = false

    var body: some View {
        SettingsPane {
            SettingsSection(title: "History", footer: "Pinned clips are kept when the history is cleared.") {
                SettingsRow(label: "Pause capturing") {
                    Toggle("", isOn: $paused).labelsHidden().toggleStyle(.switch).controlSize(.small)
                }
                SettingsRow(label: "Clear history when Stache quits") {
                    Toggle("", isOn: $clearOnQuit).labelsHidden().toggleStyle(.switch).controlSize(.small)
                }
                SettingsRow(label: "Clipboard history") {
                    Button("Clear History…") { confirmClear = true }
                }
            }

            SettingsSection(
                title: "Never save copies from",
                footer: "Copies that apps mark as passwords or temporary are always skipped."
            ) {
                ExcludedAppsEditor()
            }
        }
        .confirmationDialog("Clear the clipboard history?", isPresented: $confirmClear) {
            Button("Clear History", role: .destructive) { clearHistory() }
        } message: {
            Text("Pinned clips are kept. This can't be undone.")
        }
    }
}

// MARK: - Scratchpad

struct ScratchpadSettings: View {
    @AppStorage(AppSettings.Key.scratchpadFontSize) private var fontSize = AppSettings.defaultFontSize

    var body: some View {
        SettingsPane {
            SettingsSection(
                title: "Text",
                footer: "Each note is a markdown file in ~/Library/Application Support/Stache/Notes"
            ) {
                SettingsRow(label: "Font size") {
                    ValueSlider(value: $fontSize, range: AppSettings.fontSizeRange, step: 1) {
                        "\(Int($0)) pt"
                    }
                }
            }
        }
    }
}
