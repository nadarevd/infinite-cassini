import Foundation

// Growth attribution through 037's RPCs. In their own file because
// PostgRESTBackend.swift is already past the line limit.
extension PostgRESTBackend {
    private struct SourceParams: Encodable { var source: String; var detail: String? }
    private struct CodeParams: Encodable { var code: String }

    /// Runs a 037 request, turning "no such function" into `unsupported` so
    /// the app can ship before the migration does.
    private func growth<T>(_ work: () async throws -> T) async throws -> T {
        do {
            return try await work()
        } catch BackendError.constraint(let code, _) where Self.missingFunctionCodes.contains(code) {
            throw MeadowBackendError.unsupported("Invites aren't on this server yet.")
        }
    }

    private func growthCall(_ name: String, _ body: some Encodable) async throws -> Data {
        try await request("rpc/\(name)", method: "POST", body: try JSONEncoder().encode(body))
    }

    func setSignupSource(_ source: HeardFrom, detail: String?) async throws {
        try await growth {
            _ = try await growthCall("set_signup_source", SourceParams(source: source.rawValue, detail: detail))
        }
    }

    /// A scalar function: PostgREST answers with the bare JSON string.
    func myReferralCode() async throws -> String {
        try await growth {
            try decoder.decode(String.self, from: try await growthCall("my_referral_code", [String: String]()))
        }
    }

    /// A scalar function (041). A server without it has nothing to say.
    func latestAppVersion() async throws -> String? {
        do {
            let data = try await request("rpc/latest_app_version", method: "POST", body: Data("{}".utf8))
            return try decoder.decode(String?.self, from: data)
        } catch BackendError.constraint(let code, _) where Self.missingFunctionCodes.contains(code) {
            return nil
        }
    }

    func redeemReferralCode(_ code: String) async throws -> String? {
        try await growth {
            let data = try await growthCall("redeem_referral_code", CodeParams(code: code))
            // `returns table (referrer_handle text)`: one row, or none for a code that matches nobody.
            return try decoder.decode([[String: String]].self, from: data).first?["referrer_handle"]
        }
    }
}
