import Foundation
import MapKit

/// Address suggestions while Home is being set, from Apple Maps. Nothing typed
/// here or found is logged or stored: only the point Save writes is kept, on
/// this iPhone.
@MainActor @Observable
final class HomeSearch: NSObject, MKLocalSearchCompleterDelegate {
    private(set) var completions: [MKLocalSearchCompletion] = []
    private(set) var failed = false
    private let completer = MKLocalSearchCompleter()

    override init() {
        super.init()
        completer.delegate = self
        completer.resultTypes = [.address, .pointOfInterest]
    }

    func update(_ query: String, near region: MKCoordinateRegion?) {
        if let region { completer.region = region }
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty { completions = [] }
        completer.queryFragment = trimmed
    }

    /// Where a suggestion is, or nil when Maps has no point for it.
    func coordinate(of completion: MKLocalSearchCompletion) async -> CLLocationCoordinate2D? {
        let response = try? await MKLocalSearch(request: .init(completion: completion)).start()
        return response?.mapItems.lazy.compactMap(HomeZoneDraft.coordinate(of:)).first
    }

    nonisolated func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        let results = completer.results
        Task { @MainActor in
            self.completions = results
            self.failed = false
        }
    }

    nonisolated func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {
        Task { @MainActor in self.failed = true }
    }
}
