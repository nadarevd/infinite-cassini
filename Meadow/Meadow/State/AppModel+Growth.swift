import Foundation

// Where people came from (037): the sign-up answer and invite codes.
extension AppModel {
    /// Sends what the optional sign-up step collected, once the account
    /// exists. Never blocks or fails sign-up: the answer is a courtesy to us,
    /// so its failures are silent, while an invite code was typed by the
    /// person and its outcome is said in a toast.
    func applySignupAttribution(_ attribution: SignupAttribution) async {
        if let source = attribution.heardFrom {
            // Losing the answer costs us a data point, not the person anything.
            try? await backend.setSignupSource(source, detail: attribution.sourceDetail)
        }
        guard !attribution.inviteCode.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        let result = await Result(catching: { try await backend.redeemReferralCode(attribution.inviteCode) })
        if case .success(let handle) = result {
            analytics.log(.inviteRedeemed, ["matched": .bool(handle != nil)])
        }
        let outcome = Self.inviteOutcome(result)
        if outcome.isError {
            toasts.error(outcome.text)
        } else {
            toasts.show(outcome.text, symbol: "person.2.fill")
        }
    }

    /// The toast for a redeemed (or refused) invite code. Pure, for tests.
    /// An older server says nothing rather than blaming the code.
    nonisolated static func inviteOutcome(_ result: Result<String?, Error>) -> (text: String, isError: Bool) {
        switch result {
        case .success(let handle?):
            return ("You joined on @\(handle)'s invite.", false)
        case .success(nil):
            return ("That invite code didn't match anyone.", true)
        case .failure(MeadowBackendError.unsupported):
            return ("Invite codes aren't switched on yet. You're all set.", false)
        case .failure(let error):
            return (error.localizedDescription, true)
        }
    }

    /// This account's code, for Settings › Invite friends.
    func referralCode() async throws -> String {
        try await backend.myReferralCode()
    }
}

private extension Result where Failure == Error {
    init(catching body: () async throws -> Success) async {
        do { self = .success(try await body()) } catch { self = .failure(error) }
    }
}
