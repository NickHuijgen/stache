import AppKit
import SwiftUI

/// Plain-text editor for the current clip (an `NSTextView`, like the scratchpad, so standard
/// editing shortcuts work inside the non-activating drawer). Takes focus when it appears.
struct ClipEditor: NSViewRepresentable {
    let initialText: String
    let monospaced: Bool
    let onChange: @MainActor (String) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onChange: onChange) }

    func makeNSView(context: Context) -> NSScrollView {
        let textView = ClipEditorTextView(usingTextLayoutManager: true)
        textView.isRichText = false
        textView.importsGraphics = false
        textView.allowsUndo = true
        textView.drawsBackground = false
        textView.font = monospaced
            ? .monospacedSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
            : .systemFont(ofSize: NSFont.systemFontSize)
        textView.textColor = .labelColor
        textView.textContainerInset = NSSize(width: 4, height: 6)
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isContinuousSpellCheckingEnabled = false
        textView.autoresizingMask = [.width]
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude)
        textView.textContainer?.widthTracksTextView = true
        textView.string = initialText
        textView.delegate = context.coordinator

        let scrollView = ContainedScrollView()
        scrollView.documentView = textView
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder

        // Focus once the view is in the window, with the cursor at the end.
        DispatchQueue.main.async { [weak textView] in
            guard let textView, let window = textView.window else { return }
            window.makeFirstResponder(textView)
            textView.setSelectedRange(NSRange(location: (textView.string as NSString).length, length: 0))
        }
        return scrollView
    }

    func updateNSView(_ nsView: NSScrollView, context: Context) {
        context.coordinator.onChange = onChange
    }

    @MainActor
    final class Coordinator: NSObject, NSTextViewDelegate {
        var onChange: @MainActor (String) -> Void
        init(onChange: @escaping @MainActor (String) -> Void) { self.onChange = onChange }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            onChange(textView.string)
        }
    }
}

final class ClipEditorTextView: NSTextView {
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        performStandardEditingShortcut(event) || super.performKeyEquivalent(with: event)
    }
}

/// The editor's scroll view keeps its scrolling to itself (decision 048): a swipe that would go past
/// its top or bottom, momentum included, stops there instead of carrying on into the clipboard
/// history around it. When the clip fits and there's nothing to scroll, the history scrolls as usual.
final class ContainedScrollView: NSScrollView {
    override func scrollWheel(with event: NSEvent) {
        let visible = contentView.documentVisibleRect
        let maxOffset = (documentView?.frame.height ?? 0) - visible.height
        if ScrollContainment.swallows(deltaY: event.scrollingDeltaY, offset: visible.minY, maxOffset: maxOffset) {
            return
        }
        super.scrollWheel(with: event)
    }
}

/// Pure rule for `ContainedScrollView`, so it can be tested.
enum ScrollContainment {
    /// - Parameters:
    ///   - deltaY: the event's `scrollingDeltaY`: positive moves toward the top, negative toward the bottom.
    ///   - offset: how far the content is scrolled down from the top (a flipped document).
    ///   - maxOffset: how far it can scroll; 0 or less when everything fits.
    /// - Returns: whether to drop the event instead of letting it reach the scroll view around this one.
    nonisolated static func swallows(deltaY: CGFloat, offset: CGFloat, maxOffset: CGFloat) -> Bool {
        guard maxOffset > 0.5 else { return false } // nothing to scroll here: let the history scroll
        if deltaY < 0 { return offset >= maxOffset - 0.5 } // down, already at the bottom
        if deltaY > 0 { return offset <= 0.5 } // up, already at the top
        return false
    }
}

/// Whether a swipe up over the drawer may close it, given the scroll views under the pointer
/// (decision 048). Pure, so it can be tested.
enum CloseSwipeRule {
    struct ScrollState: Equatable, Sendable {
        /// A `ContainedScrollView`: it never hands its scrolling on.
        var keepsItsScrolling: Bool
        /// Its content is taller than it.
        var overflows: Bool
        /// It can still scroll toward the bottom.
        var canScrollDown: Bool
    }

    /// - Parameter chain: the scroll views under the pointer, innermost first.
    /// - Returns: true when the swipe is a scroll, not a close: some scroll view still takes it, or
    ///   a scroll view that keeps its scrolling to itself has content to scroll (at its end it drops
    ///   the swipe; it mustn't close the drawer instead).
    nonisolated static func blocks(_ chain: [ScrollState]) -> Bool {
        for view in chain {
            if view.canScrollDown { return true }
            if view.keepsItsScrolling && view.overflows { return true }
            // Otherwise the scroll passes on to the scroll view around this one.
        }
        return false
    }
}
