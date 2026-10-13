import CoreLocation
import Foundation

// The mystery funnel's reads (036). In their own file because
// PostgRESTBackend.swift is already past the line limit.
extension PostgRESTBackend {
    private struct NearbyQuery: Encodable {
        var lat: Double
        var lon: Double
        var radius: Int
        enum CodingKeys: String, CodingKey { case lat, lon, radius = "radius_m" }
    }

    private struct RevealQuery: Encodable {
        var seed: UUID
        var lat: Double
        var lon: Double
        enum CodingKeys: String, CodingKey { case lat, lon, seed = "seed_id" }
    }

    /// `nearby_seeds_v3`: up to 300 seeds within `radius` (the server clamps
    /// it to 50...500), nearest first, unrevealed ones without their song.
    /// A server without 036 answers from the old `nearby_seeds`, silently,
    /// and is not asked for v3 again this session.
    func nearbySeeds(around coordinate: CLLocationCoordinate2D, radius: CLLocationDistance) async throws -> [Seed] {
        if lacksMysteryFunnel { return try await legacyNearbySeeds(around: coordinate, radius: radius) }
        let query = NearbyQuery(lat: coordinate.latitude, lon: coordinate.longitude, radius: Int(radius))
        let answer = try await Self.preferringFunnel {
            try await self.funnelRPC("nearby_seeds_v3", query).map { $0.asSeed() }
        } legacy: {
            try await self.legacyNearbySeeds(around: coordinate, radius: radius)
        }
        if answer.lacksFunnel { lacksMysteryFunnel = true }
        return answer.value
    }

    /// The funnel's answer, or, when PostgREST has no such function (036 not
    /// applied), the legacy one and a note to stop asking. Any other failure
    /// is the funnel's own and is thrown as it is.
    static func preferringFunnel<T>(_ funnel: () async throws -> T,
                                    legacy: () async throws -> T) async throws -> (value: T, lacksFunnel: Bool) {
        do {
            return (try await funnel(), false)
        } catch BackendError.constraint(let code, _) where missingFunctionCodes.contains(code) {
            return (try await legacy(), true)
        }
    }

    /// `reveal_seed`: the seed with its song, remembered for good. Refused
    /// beyond 50 m (MW460), too often (MW429) or after a jump (MW430).
    func revealSeed(_ id: UUID, at coordinate: CLLocationCoordinate2D) async throws -> Seed {
        let unsupported = MeadowBackendError.unsupported("reveal_seed")
        guard !lacksMysteryFunnel else { throw unsupported }
        let query = RevealQuery(seed: id, lat: coordinate.latitude, lon: coordinate.longitude)
        let answer = try await Self.preferringFunnel {
            try await self.funnelRPC("reveal_seed", query).first?.asSeed()
        } legacy: { () -> Seed? in throw unsupported }
        guard let seed = answer.value else { throw BackendError.notFound }
        return seed
    }

    private func funnelRPC<Body: Encodable>(_ name: String, _ body: Body) async throws -> [SeedRow] {
        let data = try await request("rpc/\(name)", method: "POST", body: try JSONEncoder().encode(body))
        return try decoder.decode([SeedRow].self, from: data)
    }
}
