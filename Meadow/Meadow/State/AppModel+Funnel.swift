import CoreLocation
import Foundation

/// The mystery funnel (Figma `Meadow/Map Engagement` · 07): which fetched
/// seeds the map draws, and revealing those you walk up to. The rules are
/// `MysteryFunnel`; this is only where they meet the app.
extension AppModel {

    /// The mystery band's edge, with its hysteresis, from where you are now.
    func updateBands(at here: CLLocationCoordinate2D) {
        hiddenMysteries = MysteryFunnel.hidden(nearbySeeds, at: here, viewer: backend.currentUserID,
                                               previously: hiddenMysteries)
    }

    /// Reveals every mystery inside the ring, nearest first, and turns them
    /// over together once their covers are decoded. A server without 036
    /// cannot reveal: the old `nearby_seeds` sends the song within 80 m, so a
    /// refetch brings it and the second pass reveals it on this device.
    func revealNearby(at here: CLLocationCoordinate2D) async {
        guard await revealDue(at: here) else { return }
        await refreshNearby(force: true)
        _ = await revealDue(at: here)
    }

    /// One pass. True when the server cannot reveal and a refetch is needed.
    private func revealDue(at here: CLLocationCoordinate2D) async -> Bool {
        let due = MysteryFunnel.due(nearbySeeds, at: here, viewer: backend.currentUserID, skipping: revealsAsked)
        guard !due.isEmpty else { return false }
        let ids = due.map(\.id)
        revealsAsked.formUnion(ids)
        defer { revealsAsked.subtract(ids) }
        var revealed: [Seed] = []
        var needsRefetch = false
        for seed in due {
            guard seed.isTrackWithheld else {
                // An old server already sent the song; only the reveal is ours.
                var copy = seed
                copy.isRevealedToMe = true
                revealed.append(copy)
                continue
            }
            do {
                revealed.append(try await backend.revealSeed(seed.id, at: here))
            } catch MeadowBackendError.unsupported {
                needsRefetch = true
            } catch {
                // Refused (MW460 a step outside, MW429, MW430) or offline: the
                // next fix asks again. Never a toast: nobody asked for it.
            }
        }
        await prefetchArtwork(of: revealed)
        remember(revealed)
        applyReveals(revealed)
        if !revealed.isEmpty { analytics.log(.seedRevealed, ["count": .int(revealed.count)]) }
        return needsRefetch
    }

    /// A fetch's seeds with the reveals this device remembers folded in, and
    /// the server's new ones remembered; covers about to turn in are decoded
    /// first, so a reveal that arrives with a refetch never waits either.
    func remembered(_ seeds: [Seed]) async -> [Seed] {
        let viewer = backend.currentUserID
        let flagged = MysteryFunnel.remembering(seeds, revealed: RevealedSeeds(user: viewer).set, viewer: viewer)
        let wasMystery = Set(nearbySeeds.filter { $0.visibility(viewer: viewer) == .mystery }.map(\.id))
        await prefetchArtwork(of: flagged.filter { wasMystery.contains($0.id) && $0.isRevealedToMe })
        remember(flagged.filter(\.isRevealedToMe))
        return flagged
    }

    private func remember(_ seeds: [Seed]) {
        guard !seeds.isEmpty else { return }
        var cache = RevealedSeeds(user: backend.currentUserID)
        cache.insert(seeds.map(\.id))
    }

    /// Decodes the covers a reveal is about to turn in, at the marker's size,
    /// so the turn never waits on the network. Bounded: past
    /// `artworkPrefetchLimit` the face turns anyway and the cover lands late.
    private func prefetchArtwork(of seeds: [Seed]) async {
        let covers = seeds.compactMap { seed in
            let pixels = MarkerGeometry.artworkRect(seed.planterMarkerShape).width * 3
            return seed.track.artworkURL.map { (url: $0, pixels: pixels) }
        }
        guard !covers.isEmpty else { return }
        await withTaskGroup(of: Void.self) { race in
            race.addTask {
                await withTaskGroup(of: Void.self) { group in
                    for cover in covers {
                        group.addTask {
                            _ = await ArtworkStore.shared.image(for: ArtworkView.sized(cover.url, pixels: cover.pixels),
                                                                maxPixel: cover.pixels)
                        }
                    }
                }
            }
            race.addTask { try? await Task.sleep(for: Self.artworkPrefetchLimit) }
            await race.next()
            race.cancelAll()
        }
    }

    static let artworkPrefetchLimit = Duration.milliseconds(800)
}
