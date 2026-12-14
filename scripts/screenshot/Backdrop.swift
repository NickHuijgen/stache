import AppKit

// Sets the stage for the README screenshot (decision 040):
// - picks the sharpest screen (highest backing scale, then the main screen), so the shot is the
//   same quality whichever displays are connected;
// - covers that screen with a plain window, so the translucent drawer shows a neutral tint
//   instead of whatever is on screen (it follows light/dark mode);
// - moves the pointer onto that screen, because the drawer opens on the pointer's screen, and
//   moves it back when the script stops this helper (SIGTERM).
//
// Prints the drawer's rectangle for `screencapture -R` ("x,y,w,h" in global points, top-left
// origin), then runs until it is stopped.
// Usage: Backdrop <drawer height fraction>

let fraction = CommandLine.arguments.dropFirst().first.flatMap(Double.init) ?? 0.4

MainActor.assumeIsolated {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)

    let screens = NSScreen.screens
    guard let primary = screens.first,
          let screen = screens.max(by: { $0.backingScaleFactor < $1.backingScaleFactor })
    else { exit(1) }
    // Global display coordinates have their origin at the top-left of the primary screen.
    func topLeft(_ point: NSPoint) -> CGPoint { CGPoint(x: point.x, y: primary.frame.maxY - point.y) }

    // Same geometry as `DrawerController.drawerFrame`: just below the menu bar, full width.
    let frame = screen.frame
    let height = (frame.height * fraction).rounded()
    let drawerTop = topLeft(NSPoint(x: frame.minX, y: screen.visibleFrame.maxY))
    print("\(Int(drawerTop.x)),\(Int(drawerTop.y)),\(Int(frame.width)),\(Int(height))")
    fflush(stdout)

    let pointer = topLeft(NSEvent.mouseLocation)
    CGWarpMouseCursorPosition(topLeft(NSPoint(x: frame.midX, y: frame.minY + frame.height * 0.2)))

    let window = NSWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
    window.backgroundColor = .windowBackgroundColor
    window.level = .normal
    window.setFrame(frame, display: true)
    window.orderFrontRegardless()
    app.activate()

    signal(SIGTERM, SIG_IGN)
    let stop = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
    stop.setEventHandler {
        CGWarpMouseCursorPosition(pointer)
        exit(0)
    }
    stop.resume()
    withExtendedLifetime(stop) { app.run() }
}
