import AppKit

/// Lets a reviewer agent see and drive the review copy of Stache without computer use, so there
/// is no permission prompt and nothing touches the user's screen, keyboard or clipboard (decision 047).
/// Only the review copy creates it.
///
/// `scripts/review/review-app.sh` drops one JSON request per command in `Automation/` inside the
/// review copy's data folder. Stache carries it out on its own drawer, writes `<request>.result`
/// next to it and removes the request. Plain files, like the `stache` command's inbox: no networking.
///
/// Coordinates are points in the drawer window, from its top-left corner. Screenshots are rendered
/// at one pixel per point, so they use the same numbers.
@MainActor
final class ReviewAutomation {
    struct Request: Decodable {
        var action: String
        var x: Double?
        var y: Double?
        var count: Int?
        var dy: Double?
        var index: Int?
        var text: String?
        var key: String?
        var path: String?
    }

    struct Result: Encodable {
        var ok: Bool
        var output: String
    }

    static var directory: URL { StachePaths.support.appending(path: "Automation", directoryHint: .isDirectory) }

    private let drawer: DrawerController
    private let settings: SettingsWindowController
    private var watcher: FolderWatcher?
    /// From the last `elements`, so `press` and `type` can refer to them by number.
    private var elements: [NSAccessibilityElementProtocol] = []

    init(drawer: DrawerController, settings: SettingsWindowController) {
        self.drawer = drawer
        self.settings = settings
    }

    func start() {
        watcher = FolderWatcher(directory: Self.directory) { [weak self] in
            Task { @MainActor [weak self] in self?.processRequests() }
        }
        processRequests()
    }

    /// Requests run one at a time, in order; some wait for queued events (a click) to be handled.
    private var running: Task<Void, Never>?

    private func processRequests() {
        let previous = running
        running = Task { [weak self] in
            await previous?.value
            await self?.processPending()
        }
    }

    private func processPending() async {
        let files = (try? FileManager.default.contentsOfDirectory(
            at: Self.directory, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])) ?? []
        for file in files.filter({ $0.pathExtension == "json" }).sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            let result: Result
            do {
                let request = try JSONDecoder().decode(Request.self, from: Data(contentsOf: file))
                result = Result(ok: true, output: try await perform(request))
            } catch {
                result = Result(ok: false, output: "\(error)")
            }
            let out = file.deletingPathExtension().appendingPathExtension("result")
            // Atomic: the script waits for a non-empty file and must never read half of one.
            try? JSONEncoder().encode(result).write(to: out, options: .atomic)
            try? FileManager.default.removeItem(at: file)
        }
    }

    struct Failure: Error, CustomStringConvertible {
        let description: String
    }

    private var panel: NSPanel { drawer.window }

    private func perform(_ request: Request) async throws -> String {
        switch request.action {
        case "open":
            drawer.show()
            return "The drawer is open."
        case "close":
            drawer.hide()
            return "The drawer is closed."
        case "reopen":
            // After changing the screen: open again so the drawer takes that screen's size.
            if drawer.isVisible { drawer.hide() }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [drawer] in drawer.show() }
            return "The drawer reopens on the chosen screen."
        case "screenshot":
            return try screenshot(to: request.path)
        case "settings":
            let tab = request.text ?? "General"
            guard let path = request.path else { throw Failure(description: "no output path") }
            guard let rep = await settings.render(tab: tab),
                  let png = rep.representation(using: .png, properties: [:])
            else { throw Failure(description: "no Settings tab \"\(tab)\" (General, Clipboard, Notes)") }
            try png.write(to: URL(filePath: path))
            return "Saved \(path) (the \(tab) tab of Settings)."
        case "elements":
            return listElements()
        case "press":
            let element = try element(request.index)
            guard (element as? NSAccessibilityProtocol)?.accessibilityPerformPress() == true else {
                throw Failure(description: "element \(request.index ?? -1) doesn't support press; try click X Y")
            }
            return "Pressed element \(request.index ?? -1)."
        case "type":
            return try await type(request.text ?? "", into: request.index)
        case "click":
            return try click(x: request.x, y: request.y, count: request.count ?? 1)
        case "key":
            return try key(request.key ?? "")
        case "scroll":
            return try await scroll(x: request.x, y: request.y, dy: request.dy ?? 0)
        default:
            throw Failure(description: "unknown action \"\(request.action)\"")
        }
    }

    // MARK: - Seeing

    private func requireOpen() throws {
        guard drawer.isVisible else { throw Failure(description: "the drawer is closed: run `open` first") }
    }

    private func screenshot(to path: String?) throws -> String {
        try requireOpen()
        guard let path, let view = panel.contentView else { throw Failure(description: "no output path") }
        view.layoutSubtreeIfNeeded()
        let size = view.bounds.size
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(size.width), pixelsHigh: Int(size.height),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)
        else { throw Failure(description: "couldn't make an image") }
        rep.size = size // one pixel per point: the same numbers as `click`
        view.cacheDisplay(in: view.bounds, to: rep)
        guard let png = rep.representation(using: .png, properties: [:]) else {
            throw Failure(description: "couldn't encode the image")
        }
        try png.write(to: URL(filePath: path))
        let screen = panel.screen?.localizedName ?? "unknown screen"
        return "Saved \(path) (\(Int(size.width))×\(Int(size.height)) points, on \(screen))."
    }

    /// The drawer's accessibility tree: one line per element with a role, numbered for `press` and `type`.
    private func listElements() -> String {
        guard drawer.isVisible, let root = panel.contentView else { return "The drawer is closed." }
        elements = []
        var lines: [String] = []
        func walk(_ node: Any, depth: Int) {
            guard depth < 40, let element = node as? NSAccessibilityProtocol else { return }
            let role = element.accessibilityRole()?.rawValue ?? ""
            let label = element.accessibilityLabel() ?? element.accessibilityTitle() ?? ""
            let value = (element.accessibilityValue() as? String).map { String($0.prefix(60)) } ?? ""
            // Scroll bars come and go with the content, which would shift every number after them.
            let isContainer = [NSAccessibility.Role.group, .scrollArea, .scrollBar, .splitGroup, .layoutArea, .unknown]
                .map(\.rawValue).contains(role) || role.isEmpty
            if !isContainer || !label.isEmpty, let el = element as? NSAccessibilityElementProtocol {
                elements.append(el)
                let frame = windowFrame(of: element.accessibilityFrame())
                var line = "[\(elements.count - 1)] \(role.replacingOccurrences(of: "AX", with: ""))"
                if !label.isEmpty { line += " \"\(label)\"" }
                if !value.isEmpty { line += " value=\"\(value.replacingOccurrences(of: "\n", with: "⏎"))\"" }
                line += " at \(Int(frame.minX)),\(Int(frame.minY)) \(Int(frame.width))×\(Int(frame.height))"
                lines.append(line)
            }
            var children = element.accessibilityChildren() ?? []
            // Plain container views hide their subviews from accessibility: look inside them anyway.
            if children.isEmpty, let view = node as? NSView { children = view.subviews }
            for child in children { walk(child, depth: depth + 1) }
        }
        walk(root, depth: 0)
        return lines.isEmpty ? "No elements." : lines.joined(separator: "\n")
    }

    /// A screen rectangle (bottom-left origin) as window points from the top-left.
    private func windowFrame(of screenRect: NSRect) -> NSRect {
        let inWindow = panel.convertFromScreen(screenRect)
        let height = panel.contentView?.bounds.height ?? panel.frame.height
        return NSRect(x: inWindow.minX, y: height - inWindow.maxY, width: inWindow.width, height: inWindow.height)
    }

    private func element(_ index: Int?) throws -> NSAccessibilityElementProtocol {
        // After a restart the numbers from an earlier `elements` call still apply: list them again.
        if elements.isEmpty { _ = listElements() }
        guard let index, elements.indices.contains(index) else {
            throw Failure(description: "no element \(index ?? -1): run `elements` first")
        }
        return elements[index]
    }

    // MARK: - Doing

    /// Inserts text where the element's caret is (a text field or the note editor), like typing.
    private func type(_ text: String, into index: Int?) async throws -> String {
        try requireOpen()
        let target = try element(index)
        if let textView = target as? NSTextView {
            panel.makeFirstResponder(textView)
            textView.insertText(text, replacementRange: textView.selectedRange())
            return "Typed into the editor."
        }
        guard let element = target as? NSAccessibilityProtocol else {
            throw Failure(description: "element \(index ?? -1) doesn't take text")
        }
        // A SwiftUI field only takes text once it has focus: click its centre, like a user would,
        // and let the queued click be handled before typing.
        let frame = windowFrame(of: element.accessibilityFrame())
        _ = try click(x: frame.midX, y: frame.midY, count: 1)
        try? await Task.sleep(for: .milliseconds(150))
        let before = element.accessibilityValue() as? String ?? ""
        element.setAccessibilitySelectedText(text)
        let after = element.accessibilityValue() as? String ?? ""
        guard text.isEmpty || after != before else {
            throw Failure(description: "element \(index ?? -1) didn't take the text (its value is unchanged)")
        }
        return "Typed into element \(index ?? -1); its value is now \"\(after.prefix(60))\"."
    }

    /// A window point from the top-left, as AppKit's bottom-left window coordinates.
    private func eventLocation(x: Double?, y: Double?) throws -> NSPoint {
        try requireOpen()
        guard let x, let y else { throw Failure(description: "needs X and Y") }
        let height = panel.contentView?.bounds.height ?? panel.frame.height
        return NSPoint(x: x, y: height - y)
    }

    /// Both halves of each click are queued as events, like real ones. Sending the mouse-down
    /// directly would hang: views such as `NSTextView` track the mouse in a loop that waits for
    /// the mouse-up, which must already be in the queue.
    private func click(x: Double?, y: Double?, count: Int) throws -> String {
        let location = try eventLocation(x: x, y: y)
        for click in 1...max(1, count) {
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                guard let event = NSEvent.mouseEvent(
                    with: type, location: location, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                    windowNumber: panel.windowNumber, context: nil, eventNumber: 0, clickCount: click, pressure: 1)
                else { throw Failure(description: "couldn't make a click") }
                NSApp.postEvent(event, atStart: false)
            }
        }
        return "Clicked \(Int(x ?? 0)),\(Int(y ?? 0))\(count > 1 ? " \(count) times" : "")."
    }

    /// A trackpad-style swipe: a scroll gesture (began, changed…, ended) followed by momentum,
    /// one event per frame. How AppKit hands a scroll from one scroll view to the one around
    /// it depends on these phases, so a plain wheel event wouldn't show it.
    private func scroll(x: Double?, y: Double?, dy: Double) async throws -> String {
        let location = try eventLocation(x: x, y: y)
        // An event made from a CGEvent belongs to no window, so its location comes out as screen
        // coordinates, and the window then reads them as its own. Place it at the window point.
        let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
        let point = CGPoint(x: location.x, y: primaryHeight - location.y) // CG: top-left origin

        // (scroll phase, momentum phase, delta). Phases: 1 began, 2 changed, 4 ended; momentum 1 began, 2 continue, 3 end.
        var steps: [(Int64, Int64, Double)] = [(1, 0, 0)]
        // At most about 60 changed events (one per frame), so a long swipe finishes well within
        // the script's 5 s wait: bigger steps for bigger swipes.
        let size = max(20, abs(dy) / 60)
        let step = dy >= 0 ? -size : size // positive dy scrolls down: content moves up
        var remaining = abs(dy)
        while remaining > 0 {
            let amount = min(remaining, size)
            steps.append((2, 0, step * amount / size))
            remaining -= amount
        }
        steps.append((4, 0, 0))
        steps.append((0, 1, -10 * (dy >= 0 ? 1 : -1)))
        for _ in 0..<5 { steps.append((0, 2, -5 * (dy >= 0 ? 1 : -1))) }
        steps.append((0, 3, 0))

        for (phase, momentum, delta) in steps {
            guard let cgEvent = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 1,
                                        wheel1: Int32(delta), wheel2: 0, wheel3: 0)
            else { throw Failure(description: "couldn't make a scroll") }
            cgEvent.location = point
            cgEvent.setIntegerValueField(.scrollWheelEventIsContinuous, value: 1)
            cgEvent.setIntegerValueField(.scrollWheelEventScrollPhase, value: phase)
            cgEvent.setIntegerValueField(.scrollWheelEventMomentumPhase, value: momentum)
            cgEvent.setDoubleValueField(.scrollWheelEventPointDeltaAxis1, value: delta)
            cgEvent.setDoubleValueField(.scrollWheelEventFixedPtDeltaAxis1, value: delta)
            guard let event = NSEvent(cgEvent: cgEvent) else { throw Failure(description: "couldn't make a scroll") }
            // Straight to the window: a queued scroll event reaches no window in an app that isn't active.
            panel.sendEvent(event)
            try? await Task.sleep(for: .milliseconds(16)) // about one frame, like a real swipe
        }
        return "Swiped \(Int(dy)) points at \(Int(x ?? 0)),\(Int(y ?? 0)) (positive scrolls down), with momentum."
    }

    /// ⌘C, ⌘X and ⌘V in the note editor or a focused text field (whose field editor is also an
    /// `NSTextView`), always against the private clipboard. Anything else is refused rather than
    /// sent to the system clipboard.
    private func clipboardCommand(_ name: String) throws -> String {
        guard let textView = panel.firstResponder as? NSTextView, textView.isEditable else {
            throw Failure(description: "cmd+\(name) needs the note editor or a text field to have focus (click it first)")
        }
        let pasteboard = StacheInstance.pasteboard
        let selection = textView.selectedRange()
        switch name {
        case "c", "x":
            guard selection.length > 0 else { return "Nothing selected." }
            pasteboard.clearContents()
            pasteboard.setString((textView.string as NSString).substring(with: selection), forType: .string)
            if name == "x" { textView.insertText("", replacementRange: selection) }
            return name == "c" ? "Copied the selection." : "Cut the selection."
        default:
            guard let text = pasteboard.string(forType: .string) else { return "Nothing to paste." }
            textView.insertText(text, replacementRange: selection)
            return "Pasted."
        }
    }

    private static let keyCodes: [String: UInt16] = [
        "return": 36, "tab": 48, "space": 49, "delete": 51, "escape": 53, "esc": 53,
        "left": 123, "right": 124, "down": 125, "up": 126, "home": 115, "end": 119,
        "pageup": 116, "pagedown": 121, "forwarddelete": 117,
        "a": 0, "s": 1, "d": 2, "f": 3, "h": 4, "g": 5, "z": 6, "x": 7, "c": 8, "v": 9, "b": 11, "q": 12,
        "w": 13, "e": 14, "r": 15, "y": 16, "t": 17, "o": 31, "u": 32, "i": 34, "p": 35, "l": 37,
        "j": 38, "k": 40, "n": 45, "m": 46, "[": 33, "]": 30, ",": 43, ".": 47, "/": 44,
    ]

    private static let keyCharacters: [String: String] = [
        "return": "\r", "tab": "\t", "space": " ", "delete": "\u{7F}", "escape": "\u{1B}", "esc": "\u{1B}",
        "left": "\u{F702}", "right": "\u{F703}", "down": "\u{F701}", "up": "\u{F700}",
        "home": "\u{F729}", "end": "\u{F72B}", "pageup": "\u{F72C}", "pagedown": "\u{F72D}", "forwarddelete": "\u{F728}",
    ]

    /// A key with optional modifiers, e.g. `return`, `down`, `cmd+shift+]`, `ctrl+tab`.
    private func key(_ combo: String) throws -> String {
        try requireOpen()
        var parts = combo.lowercased().split(separator: "+").map(String.init)
        guard let name = parts.popLast(), let code = Self.keyCodes[name] else {
            throw Failure(description: "unknown key \"\(combo)\"")
        }
        var flags: NSEvent.ModifierFlags = []
        for part in parts {
            switch part {
            case "cmd", "command": flags.insert(.command)
            case "shift": flags.insert(.shift)
            case "opt", "option", "alt": flags.insert(.option)
            case "ctrl", "control": flags.insert(.control)
            default: throw Failure(description: "unknown modifier \"\(part)\"")
            }
        }
        let characters = Self.keyCharacters[name] ?? name
        // A real Shift-Tab types the backtab character (U+0019), not a tab: text views map it to insertBacktab:.
        let typed = flags.contains(.shift) ? (name == "tab" ? "\u{19}" : characters.uppercased()) : characters
        guard let event = NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: flags, timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: panel.windowNumber, context: nil,
            characters: typed,
            charactersIgnoringModifiers: name == "tab" && flags.contains(.shift) ? typed : characters, isARepeat: false, keyCode: code)
        else { throw Failure(description: "couldn't make a key press") }
        // Copy, cut and paste use the review copy's private clipboard, never the user's.
        if flags == [.command], ["c", "x", "v"].contains(name) {
            return try clipboardCommand(name)
        }
        // The drawer's own keys first (Esc, note shortcuts), then whatever has focus in the drawer.
        if drawer.handleDrawerKey(event) { return "Pressed \(combo) (drawer shortcut)." }
        if !flags.isDisjoint(with: [.command, .control, .option]), panel.performKeyEquivalent(with: event) {
            return "Pressed \(combo)."
        }
        if let responder = panel.firstResponder, responder !== panel {
            responder.keyDown(with: event)
        } else {
            panel.sendEvent(event)
        }
        return "Pressed \(combo)."
    }
}
