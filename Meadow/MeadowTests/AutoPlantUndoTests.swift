import XCTest
@testable import Meadow

/// Undo after an auto-plant: the mock refuses what `unplant_seed` (027)
/// refuses, and every failure reads as a sentence, including a server that
/// does not have the function yet.
@MainActor
final class AutoPlantUndoTests: XCTestCase {

    func testMockUndoesYourFreshSeedOnce() async throws {
        let backend = MockBackend()
        let track = MusicTrack(provider: .previewCatalog, providerTrackID: "1440857781",
                               title: "Clair de Lune", artistName: "Claude Debussy")
        let seed = try await backend.plantSeed(track: track, message: nil,
                                               at: WriteLocation(latitude: 44.65, longitude: -63.57, places: []),
                                               lifetime: GameRules.freeSeedLifetime)

        try await backend.unplantSeed(id: seed.id)
        let planted = try await backend.gardenSeeds().planted
        check(!planted.contains { $0.id == seed.id }, "the undone seed leaves the garden")

        let again = await code { try await backend.unplantSeed(id: seed.id) }
        check(again == "MW008", "a second undo is refused as not yours")
        let stranger = await code { try await backend.unplantSeed(id: UUID()) }
        check(stranger == "MW008", "a seed that is not yours is refused")
    }

    func testFailureMessages() {
        let message = AutoPlantUndo.failureMessage
        check(message(BackendError.constraint(code: "MW009", message: "It is too late to undo this seed."))
              == "It is too late to undo this seed.", "the server's own refusal is shown as written")
        check(message(BackendError.constraint(code: "PGRST202", message: "Something went wrong."))
              == "Undo isn't available yet. The seed stays planted.", "a server without 027 gets a plain sentence")
        check(message(URLError(.notConnectedToInternet)) == "Couldn't undo that. The seed is still planted.",
              "anything else says the seed is still there")
    }

    private func code(_ work: () async throws -> Void) async -> String? {
        do {
            try await work()
            return nil
        } catch BackendError.constraint(let code, _) {
            return code
        } catch {
            return "other"
        }
    }
}
