import SwiftUI

/// Lets drawer content close the drawer, e.g. after copying a clip.
/// Read it with `@Environment(\.closeDrawer)` and call it like a function.
struct CloseDrawerAction {
    private let handler: @MainActor () -> Void

    init(_ handler: @escaping @MainActor () -> Void = {}) {
        self.handler = handler
    }

    @MainActor
    func callAsFunction() {
        handler()
    }
}

extension EnvironmentValues {
    @Entry var closeDrawer = CloseDrawerAction()
}
