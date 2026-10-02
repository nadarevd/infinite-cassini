import SwiftUI

/// Starts the planting flow from anywhere in the tab hierarchy.
///
/// Planting is owned by the tab view, which presents song search and checks the
/// weekly allowance first. Screens that want to offer it call this rather than
/// presenting their own sheet, so every entry point gets the same check.
struct StartPlantingAction {
    private let start: @MainActor () -> Void

    init(_ start: @escaping @MainActor () -> Void) { self.start = start }

    @MainActor func callAsFunction() { start() }
}

extension EnvironmentValues {
    /// Does nothing outside the tab view, e.g. in previews.
    @Entry var startPlanting = StartPlantingAction {}
}
