import SwiftUI
import StoreKit

/// One purchase or restore in flight, for any Meadow+ surface: the busy
/// state, the outcome and the alert, so each sheet only lays itself out.
@MainActor
@Observable
final class PlusPurchase {
    private(set) var isBusy = false
    var failure: String?

    /// True when the person is now a member (paid or trial).
    func buy(_ plan: SubscriptionStore.Plan, model: AppModel) async -> Bool {
        isBusy = true
        defer { isBusy = false }
        do {
            if case .subscribed = try await model.purchasePlus(plan) { return true }
        } catch {
            // Backing out of the payment sheet is not a failure.
            failure = Self.failureMessage(for: error)
        }
        return false
    }

    /// StoreKit 2's and StoreKit 1's "the person cancelled".
    static func isCancellation(_ error: Error) -> Bool {
        if case StoreKitError.userCancelled = error { return true }
        if let error = error as? SKError, error.code == .paymentCancelled { return true }
        return false
    }

    /// What the alert says for a failed purchase or restore; nil when the
    /// person backed out (Apple's sign-in or payment sheet cancelled).
    static func failureMessage(for error: Error) -> String? {
        isCancellation(error) ? nil : error.localizedDescription
    }

    func restore(model: AppModel) async -> Bool {
        isBusy = true
        defer { isBusy = false }
        do {
            if try await model.restorePlus() {
                model.toasts.show("Meadow+ restored", symbol: "checkmark.seal.fill")
                return true
            }
            failure = "No Meadow+ subscription was found on this Apple Account."
        } catch {
            failure = Self.failureMessage(for: error)
        }
        return false
    }
}

extension View {
    func plusPurchaseAlert(_ purchase: PlusPurchase) -> some View {
        alert("Couldn't complete that", isPresented: .init(
            get: { purchase.failure != nil }, set: { if !$0 { purchase.failure = nil } })) {
            Button("OK") { purchase.failure = nil }
        } message: {
            Text(purchase.failure ?? "")
        }
    }
}

/// The green primary button. Gold never fills a button (00 Identity).
struct PlusPrimaryButton: View {
    var title: String
    var isBusy = false
    /// The sky paywalls use their own green (`Meadow.PlusSky.cta`) and a
    /// taller pill on the full paywall.
    var fill: Color = Meadow.accent
    var height: CGFloat = 52
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if isBusy { ProgressView().tint(Meadow.onAccent) }
                Text(title).font(.headline)
            }
            .foregroundStyle(Meadow.onAccent)
            .frame(maxWidth: .infinity, minHeight: height)
            .padding(.horizontal, 16)
            .background(fill, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.pressable)
        .disabled(isBusy)
    }
}

/// A quiet text button under the primary one ("Not now", "See everything").
struct PlusQuietButton: View {
    var title: String
    var tint: Color = Meadow.link
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .foregroundStyle(tint)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Restore, Terms of Use and Privacy: on every surface that sells (3.1.2).
struct PlusLegalLinks: View {
    var purchase: PlusPurchase
    var tint: Color = Meadow.link
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ViewThatFits {
            HStack(spacing: 22) { links }
            VStack(spacing: 8) { links }
        }
        .scaledFont(12, weight: .medium, relativeTo: .caption)
        .foregroundStyle(tint)
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder private var links: some View {
        Button("Restore Purchases") {
            Task { if await purchase.restore(model: model) { dismiss() } }
        }
        .disabled(purchase.isBusy)
        Link("Terms of Use (EULA)", destination: MeadowPlusContract.eulaURL)
        Link("Privacy Policy", destination: MeadowPlusContract.privacyURL)
    }
}
