import AppKit
import SwiftUI

/// `NSTextView` (TextKit 2) with live markdown styling, wrapped for SwiftUI.
/// SwiftUI's `TextEditor` can't do incremental attribute styling, hence AppKit (decision 010).
/// One text view shows whichever note is open: `NotesLibrary` swaps documents through
/// the coordinator (`NoteEditor`), so switching notes doesn't rebuild the view (decision 036).
struct MarkdownTextView: NSViewRepresentable {
    let library: NotesLibrary

    func makeCoordinator() -> Coordinator {
        Coordinator(library: library)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let textView = StacheTextView(usingTextLayoutManager: true)
        textView.configureForMarkdown()
        textView.autoresizingMask = [.width]
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.minSize = .zero
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude)
        textView.textContainer?.widthTracksTextView = true
        textView.textContainer?.containerSize = NSSize(width: 0, height: CGFloat.greatestFiniteMagnitude)

        let coordinator = context.coordinator
        coordinator.textView = textView
        textView.delegate = coordinator
        textView.textStorage?.delegate = coordinator
        library.attach(coordinator)

        let scrollView = NSScrollView()
        scrollView.documentView = textView
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder
        return scrollView
    }

    func updateNSView(_ nsView: NSScrollView, context: Context) {}

    static func dismantleNSView(_ nsView: NSScrollView, coordinator: Coordinator) {
        coordinator.detachDocument()
    }

    // MARK: - Coordinator

    @MainActor
    // The text view's storage is only edited on the main thread, so the delegate callback
    // arrives there; @preconcurrency checks that at runtime instead of at compile time.
    final class Coordinator: NSObject, NSTextViewDelegate, @preconcurrency NSTextStorageDelegate, NoteEditor {
        let library: NotesLibrary
        weak var textView: StacheTextView?
        /// The note shown right now.
        private(set) var document: ScratchpadDocument?

        private var defaultsObserver: NSObjectProtocol?

        init(library: NotesLibrary) {
            self.library = library
            super.init()
            defaultsObserver = NotificationCenter.default.addObserver(
                forName: UserDefaults.didChangeNotification, object: nil, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.fontSizeMayHaveChanged() }
            }
        }

        isolated deinit {
            if let defaultsObserver { NotificationCenter.default.removeObserver(defaultsObserver) }
        }

        /// Font size setting changed: restyle the whole document once (not per keystroke).
        private func fontSizeMayHaveChanged() {
            guard MarkdownTheme.reloadFontSize(), let textView, let storage = textView.textStorage else { return }
            textView.typingAttributes = MarkdownTheme.baseAttributes
            let all = NSRange(location: 0, length: storage.length)
            storage.beginEditing()
            for paragraph in MarkdownStyler.restylePlan(TextStorageLineSource(storage: storage), edited: all) {
                MarkdownTheme.apply(paragraph, to: storage)
            }
            storage.endEditing()
        }

        /// Replaces the whole text (switching notes, external change). Not undoable and not an "edit".
        func replaceAll(with text: String) {
            guard let textView, let storage = textView.textStorage, storage.string != text else { return }
            let selection = textView.selectedRange()
            storage.replaceCharacters(in: NSRange(location: 0, length: storage.length), with: text)
            let location = min(selection.location, storage.length)
            textView.setSelectedRange(NSRange(location: location, length: 0))
            textView.undoManager?.removeAllActions(withTarget: storage)
            library.activeTextChanged(preview: NoteSummary.preview(of: storage.mutableString))
        }

        // MARK: NoteEditor

        func show(_ document: ScratchpadDocument, selection: NSRange?) {
            guard let textView, document !== self.document else { return }
            detachDocument()
            self.document = document
            // Load the text before connecting: once connected, `currentText` reads the view.
            replaceAll(with: document.currentText)
            document.textSource = { [weak textView] in textView?.string }
            document.onExternalChange = { [weak self] text in self?.replaceAll(with: text) }
            // Each note keeps its own cursor; undo history doesn't cross notes.
            let length = (textView.string as NSString).length
            let wanted = selection ?? NSRange(location: 0, length: 0)
            let location = min(wanted.location, length)
            let range = NSRange(location: location, length: min(wanted.length, length - location))
            textView.setSelectedRange(range)
            textView.scrollRangeToVisible(range)
            textView.undoManager?.removeAllActions()
        }

        /// Hands the shown note its final text (it saves if it has unsaved edits).
        func detachDocument() {
            guard let document else { return }
            document.detach(finalText: textView?.string ?? document.currentText)
            self.document = nil
        }

        var selectedRange: NSRange { textView?.selectedRange() ?? NSRange(location: 0, length: 0) }

        func focus() {
            guard let textView, let window = textView.window else { return }
            window.makeFirstResponder(textView)
            textView.scrollRangeToVisible(textView.selectedRange())
        }

        func append(_ text: String) {
            guard let textView, let storage = textView.textStorage else { return }
            let addition = NoteText.addition(text, after: storage.string)
            let end = NSRange(location: storage.length, length: 0)
            // Through the text view, so it is undoable, restyled and saved like typing.
            guard textView.shouldChangeText(in: end, replacementString: addition) else { return }
            storage.replaceCharacters(in: end, with: addition)
            textView.didChangeText()
        }

        // MARK: NSTextStorageDelegate

        /// Re-styles only the paragraphs the edit touched (plus any whose fence state changed).
        /// Changing attributes (not characters) here is allowed by `NSTextStorage`.
        func textStorage(
            _ textStorage: NSTextStorage,
            didProcessEditing editedMask: NSTextStorageEditActions,
            range editedRange: NSRange,
            changeInLength delta: Int
        ) {
            guard editedMask.contains(.editedCharacters) else { return }
            let plan = MarkdownStyler.restylePlan(TextStorageLineSource(storage: textStorage), edited: editedRange)
            for paragraph in plan {
                MarkdownTheme.apply(paragraph, to: textStorage)
            }
        }

        // MARK: NSTextViewDelegate

        func textDidChange(_ notification: Notification) {
            document?.noteEdited()
            if let storage = textView?.textStorage {
                library.activeTextChanged(preview: NoteSummary.preview(of: storage.mutableString))
            }
        }

        func textView(_ textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
            switch commandSelector {
            case #selector(NSResponder.insertNewline(_:)):
                return continueList(in: textView)
            case #selector(NSResponder.insertTab(_:)):
                return indentListItems(in: textView, outdent: false)
            case #selector(NSResponder.insertBacktab(_:)):
                return indentListItems(in: textView, outdent: true)
            default:
                return false
            }
        }

        /// Return on a list line continues the list; Return on an empty item ends it.
        private func continueList(in textView: NSTextView) -> Bool {
            let selection = textView.selectedRange()
            guard selection.length == 0, let storage = textView.textStorage else { return false }
            let text = storage.string as NSString
            let paragraph = text.paragraphRange(for: NSRange(location: selection.location, length: 0))
            if let raw = paragraph.location < storage.length
                ? storage.attribute(.stacheFence, at: paragraph.location, effectiveRange: nil) as? Int : nil,
               MarkdownStyler.FenceKind(rawValue: raw) != MarkdownStyler.FenceKind.none {
                return false // inside a code block: plain newline
            }
            let content = MarkdownStyler.contentRange(of: paragraph, in: text)
            switch MarkdownStyler.listContinuation(for: text.substring(with: content)) {
            case .notAList:
                return false
            case .endList:
                textView.insertText("", replacementRange: content)
                return true
            case .continueList(let prefix, let currentPrefixLength):
                guard selection.location >= content.location + currentPrefixLength else { return false }
                textView.insertText("\n" + prefix, replacementRange: selection)
                return true
            }
        }

        /// Tab indents every list line in the selection; Shift-Tab outdents every line in it,
        /// list or not (decision 051).
        private func indentListItems(in textView: NSTextView, outdent: Bool) -> Bool {
            let selection = textView.selectedRange()
            let text = textView.string as NSString
            let block = text.paragraphRange(for: selection)
            var lines: [String] = []
            var changed = false
            var firstDelta = 0
            var totalDelta = 0
            var location = block.location
            while location < NSMaxRange(block) {
                let paragraph = text.paragraphRange(for: NSRange(location: location, length: 0))
                let content = MarkdownStyler.contentRange(of: paragraph, in: text)
                let line = text.substring(with: content)
                let terminator = text.substring(with: NSRange(location: NSMaxRange(content),
                                                              length: NSMaxRange(paragraph) - NSMaxRange(content)))
                let newLine = (outdent ? MarkdownStyler.outdented(line) : MarkdownStyler.indented(line)) ?? line
                if newLine != line {
                    changed = true
                    let delta = (newLine as NSString).length - content.length
                    if location == block.location { firstDelta = delta }
                    totalDelta += delta
                }
                lines.append(newLine + terminator)
                guard NSMaxRange(paragraph) > location else { break }
                location = NSMaxRange(paragraph)
            }
            // Nothing to change: Tab off a list inserts a tab as usual. Shift-Tab is always ours:
            // its default would move focus or type a tab.
            guard changed else { return outdent }

            let replacement = lines.joined()
            guard textView.shouldChangeText(in: block, replacementString: replacement) else { return true }
            textView.textStorage?.replaceCharacters(in: block, with: replacement)
            textView.didChangeText()
            let start = max(block.location, selection.location + firstDelta)
            let end = max(start, NSMaxRange(selection) + totalDelta)
            textView.setSelectedRange(NSRange(location: start, length: end - start))
            return true
        }
    }
}

/// Text view with the scratchpad's behaviour: checkbox clicks, ⌘-click links, and its own
/// handling of standard editing shortcuts (the drawer is a non-activating panel in an
/// agent app, so the main menu's key equivalents can't be relied on).
final class StacheTextView: NSTextView {
    private var keyObserver: NSObjectProtocol?
    /// Draws list bullets and checkboxes (the layout manager holds its delegate weakly).
    private let markerLayout = MarkerLayout()

    func configureForMarkdown() {
        isRichText = false                 // copy/paste plain markdown only
        importsGraphics = false
        allowsUndo = true
        usesFindBar = true
        isIncrementalSearchingEnabled = true
        drawsBackground = false
        textContainerInset = NSSize(width: 14, height: 12)
        typingAttributes = MarkdownTheme.baseAttributes
        textLayoutManager?.delegate = markerLayout

        // Spelling follows the system settings; substitutions that would corrupt markdown are off.
        isContinuousSpellCheckingEnabled = true
        isAutomaticSpellingCorrectionEnabled = NSSpellChecker.isAutomaticSpellingCorrectionEnabled
        isAutomaticTextReplacementEnabled = NSSpellChecker.isAutomaticTextReplacementEnabled
        isAutomaticQuoteSubstitutionEnabled = false
        isAutomaticDashSubstitutionEnabled = false
        isAutomaticLinkDetectionEnabled = false
        isAutomaticDataDetectionEnabled = false
    }

    // MARK: Focus

    /// When the drawer opens and nothing has focus yet, the scratchpad takes it.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let keyObserver { NotificationCenter.default.removeObserver(keyObserver) }
        keyObserver = nil
        guard let window else { return }
        keyObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didBecomeKeyNotification, object: window, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.takeFocusIfNothingFocused() }
        }
        if window.isKeyWindow { takeFocusIfNothingFocused() }
    }

    private func takeFocusIfNothingFocused() {
        guard let window, window.firstResponder == nil || window.firstResponder === window else { return }
        window.makeFirstResponder(self)
    }

    // MARK: Mouse

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        let index = characterIndexForInsertion(at: point)

        if event.modifierFlags.contains(.command), let url = attributeValue(.stacheLink, near: index) as? String,
           let target = URL(string: url), target.scheme != nil {
            NSWorkspace.shared.open(target)
            return
        }
        if let boxRange = checkboxRange(near: index) {
            toggleCheckbox(in: boxRange)
            return
        }
        super.mouseDown(with: event)
    }

    private func attributeValue(_ key: NSAttributedString.Key, near index: Int) -> Any? {
        guard let storage = textStorage else { return nil }
        for candidate in [index, index - 1] where candidate >= 0 && candidate < storage.length {
            if let value = storage.attribute(key, at: candidate, effectiveRange: nil) { return value }
        }
        return nil
    }

    /// The `[ ]` / `[x]` under a click anywhere on a drawn checkbox (decision 051).
    private func checkboxRange(near index: Int) -> NSRange? {
        guard let storage = textStorage else { return nil }
        for candidate in [index, index - 1] where candidate >= 0 && candidate < storage.length {
            guard let offset = storage.attribute(.stacheCheckbox, at: candidate, effectiveRange: nil) as? Int
            else { continue }
            let box = NSRange(location: candidate + offset, length: 3)
            guard box.location >= 0, NSMaxRange(box) <= storage.length else { continue }
            let mark = (storage.string as NSString).substring(with: box)
            if ["[ ]", "[x]", "[X]"].contains(mark) { return box }
        }
        return nil
    }

    /// Flips `[ ]` ↔ `[x]` as an undoable edit, without moving the cursor.
    private func toggleCheckbox(in boxRange: NSRange) {
        let markRange = NSRange(location: boxRange.location + 1, length: 1)
        let current = (string as NSString).substring(with: markRange)
        let replacement = current == " " ? "x" : " "
        let selection = selectedRange()
        guard shouldChangeText(in: markRange, replacementString: replacement) else { return }
        textStorage?.replaceCharacters(in: markRange, with: replacement)
        didChangeText()
        setSelectedRange(selection)
    }

    // MARK: Keyboard

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard window?.firstResponder === self, event.type == .keyDown else {
            return super.performKeyEquivalent(with: event)
        }
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        guard flags.contains(.command), !flags.contains(.control), !flags.contains(.option) else {
            return super.performKeyEquivalent(with: event)
        }
        if performStandardEditingShortcut(event) { return true }
        let shift = flags.contains(.shift)
        switch event.charactersIgnoringModifiers?.lowercased() {
        case "f" where !shift: textFinderAction(.showFindInterface)
        case "g": textFinderAction(shift ? .previousMatch : .nextMatch)
        case "e" where !shift: textFinderAction(.setSearchString)
        default:
            return super.performKeyEquivalent(with: event)
        }
        return true
    }

    private func textFinderAction(_ action: NSTextFinder.Action) {
        let item = NSMenuItem()
        item.tag = action.rawValue
        performTextFinderAction(item)
    }
}
