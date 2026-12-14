import AppKit
import SwiftUI

/// One clipboard history row: source app icon, first ~3 lines, relative age, hover actions.
struct ClipRow: View {
    let clip: Clip
    let isSelected: Bool
    let now: Date
    /// Click: make this clip current and open it for editing (decision 032).
    let onSelect: (_ plainOnly: Bool) -> Void
    let onTogglePin: () -> Void
    let onDelete: () -> Void
    /// Image clips only: the PNG to show, the box its thumbnail fits in (bigger in the Current
    /// card), and whether it is expanded to full width and full resolution (decision 035).
    var imageURL: URL? = nil
    var imageBox: CGSize = ThumbnailLayout.rowBox
    var imageExpanded = false

    @State private var hovering = false

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            AppIcon(bundleID: clip.sourceAppBundleID)
                .padding(.top, 1)

            if clip.isImage {
                VStack(alignment: .leading, spacing: 4) {
                    ClipThumbnail(
                        url: imageURL,
                        pixelSize: clip.imagePixelSize,
                        box: imageExpanded ? ThumbnailLayout.expandedBox : imageBox,
                        useCache: !imageExpanded
                    )
                    Text(["Image", clip.imageSizeText].compactMap { $0 }.joined(separator: " · "))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                Text(Self.preview(of: clip.plain))
                    .font(clip.looksLikeCode ? .system(.body, design: .monospaced) : .body)
                    .lineLimit(3)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if hovering || isSelected {
                actions
            } else {
                Text(Self.relativeAge(from: clip.createdAt, to: now))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .frame(minHeight: 44, alignment: .top)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(isSelected ? Color.accentColor.opacity(0.22)
                      : hovering ? Color.primary.opacity(0.06) : .clear)
        )
        .contentShape(Rectangle())
        .onTapGesture {
            onSelect(NSEvent.modifierFlags.contains(.option))
        }
        .onHover { hovering = $0 }
        .help(clip.isImage ? (imageExpanded ? "Click to shrink · Return: copy and close"
                              : "Click to copy and enlarge · Return: copy and close")
              : "Click to copy and edit · ⌥-click: plain text · Return: copy and close")
    }

    /// Same size and hit area as the notes sidebar's pin button (`NoteRow.pinButton`).
    private var actions: some View {
        HStack(spacing: 2) {
            Button(action: onTogglePin) {
                Image(systemName: clip.pinned ? "pin.slash" : "pin")
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .help(clip.pinned ? "Unpin (⌘P)" : "Pin (⌘P)")
            Button(action: onDelete) {
                Image(systemName: "trash")
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .help("Delete (⌘⌫)")
        }
        .buttonStyle(.plain)
        .foregroundStyle(.secondary)
        .font(.system(size: 12))
        // The buttons are taller than the age label they replace: keep the row from growing.
        .padding(.vertical, -4)
    }

    /// First lines of the clip, without leading blank lines, capped for cheap layout.
    static func preview(of text: String) -> String {
        let trimmed = text.drop { $0.isWhitespace }
        return String(trimmed.prefix(300))
    }

    /// "now", "2 min", "3 h", "4 d".
    static func relativeAge(from date: Date, to now: Date) -> String {
        let seconds = max(0, Int(now.timeIntervalSince(date)))
        switch seconds {
        case ..<60: return "now"
        case ..<3_600: return "\(seconds / 60) min"
        case ..<86_400: return "\(seconds / 3_600) h"
        default: return "\(seconds / 86_400) d"
        }
    }
}

/// Small source-app icon, cached per bundle ID.
private struct AppIcon: View {
    let bundleID: String?

    var body: some View {
        Group {
            if let image = AppIconCache.icon(for: bundleID) {
                Image(nsImage: image).resizable()
            } else {
                Image(systemName: "doc.on.clipboard").foregroundStyle(.secondary)
            }
        }
        .frame(width: 18, height: 18)
    }
}

@MainActor
private enum AppIconCache {
    private static var cache: [String: NSImage] = [:]
    private static var missing: Set<String> = []

    static func icon(for bundleID: String?) -> NSImage? {
        guard let bundleID, !missing.contains(bundleID) else { return nil }
        if let cached = cache[bundleID] { return cached }
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else {
            missing.insert(bundleID)
            return nil
        }
        let icon = NSWorkspace.shared.icon(forFile: url.path)
        icon.size = NSSize(width: 18, height: 18)
        cache[bundleID] = icon
        return icon
    }
}
