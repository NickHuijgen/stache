import SwiftUI

/// Onboarding card shown at the top of the clipboard list while pasteboard access is
/// not "Always Allow" (decision 019). Polling is stopped in these states.
struct ClipboardAccessCard: View {
    let access: ClipboardAccess
    let onRequestAccess: () -> Void
    let onOpenSettings: () -> Void
    let onCheckAgain: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(title, systemImage: "hand.raised")
                .font(.callout.weight(.semibold))
            Text(message)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                if access == .notDetermined {
                    Button("Enable Clipboard History", action: onRequestAccess)
                        .buttonStyle(.borderedProminent)
                } else {
                    Button("Open System Settings", action: onOpenSettings)
                        .buttonStyle(.borderedProminent)
                    Button("Check Again", action: onCheckAgain)
                }
            }
            .controlSize(.small)
            .padding(.top, 2)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 8).fill(.quaternary.opacity(0.5)))
    }

    private var title: String {
        switch access {
        case .notDetermined: "Allow clipboard history"
        case .ask: "Set Stache to “Always Allow”"
        case .denied: "Clipboard access is turned off"
        case .allowed: ""
        }
    }

    private var message: String {
        switch access {
        case .notDetermined:
            "macOS asks before apps read the clipboard. Click below once: macOS shows its prompt and adds Stache to System Settings, where you can choose “Always Allow”."
        case .ask:
            "Stache only reads the clipboard when access is “Always Allow”, so you never get a prompt for every copy. In System Settings → Privacy & Security, find Stache under pasteboard access and choose “Always Allow”."
        case .denied:
            "Stache can't keep a clipboard history while access is denied. Change it to “Always Allow” in System Settings → Privacy & Security."
        case .allowed:
            ""
        }
    }
}
