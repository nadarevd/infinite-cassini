import SwiftUI
import StoreKit

/// Meadow+ paywall. Real StoreKit purchases; Apple owns the payment sheet.
///
/// The headline is driven by whatever the user just tried to do, so this reads
/// as an answer to their action rather than an ad.
struct PaywallView: View {
    var reason: PaywallReason = .browsing

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var selected: SubscriptionStore.Plan = .yearly
    @State private var isPurchasing = false
    @State private var isRestoring = false
    @State private var failure: String?

    /// What Meadow+ actually changes. Ordered by how much people care.
    private let perks = [
        "Plant as many seeds as you like — no weekly limit",
        "Your seeds live 30 days instead of 7",
        "Export collected seeds to an Apple Music playlist",
        "Full stats history — month, 6 months, a year",
        "Every marker skin for the seeds you leave behind",
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    header
                    Spacer(minLength: 28)
                    perkList
                    Spacer(minLength: 24)
                    plans
                    purchaseButton
                    legal
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
            .background(backdrop)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isRestoring ? "Restoring…" : "Restore") {
                        Task { await restore() }
                    }
                    .disabled(isRestoring)
                }
            }
            .task { if model.subscriptions.products.isEmpty { await model.subscriptions.load() } }
            .onChange(of: model.isPremium) { _, entitled in
                if entitled { dismiss() }
            }
            .alert("Couldn't complete that", isPresented: .init(
                get: { failure != nil }, set: { if !$0 { failure = nil } })) {
                Button("OK") { failure = nil }
            } message: {
                Text(failure ?? "")
            }
        }
    }

    // MARK: - Header

    private var backdrop: some View {
        LinearGradient(
            colors: [Theme.meadowGreen.opacity(0.45), Color(.systemBackground)],
            startPoint: .top, endPoint: .center)
        .ignoresSafeArea()
    }

    private var header: some View {
        VStack(spacing: 8) {
            Text("Meadow+")
                .font(.system(size: 40, weight: .bold, design: .rounded))
                .tracking(-1)
            Text(reason.headline)
                .font(.headline)
                .multilineTextAlignment(.center)
            Text(reason.subheadline)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 8)
        }
        .padding(.top, 8)
    }

    private var perkList: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(perks, id: \.self) { perk in
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Image(systemName: "checkmark")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(Theme.meadowGreen)
                    Text(perk)
                        .font(.subheadline)
                    Spacer(minLength: 0)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Plans

    @ViewBuilder
    private var plans: some View {
        if let reasonText = model.subscriptions.unavailableReason, model.subscriptions.products.isEmpty {
            Text(reasonText)
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.vertical, 12)
        } else {
            HStack(spacing: 12) {
                ForEach(SubscriptionStore.Plan.allCases) { plan in
                    if let product = model.subscriptions.product(for: plan) {
                        planCard(plan, product)
                    }
                }
            }
            .padding(.bottom, 16)
        }
    }

    private func planCard(_ plan: SubscriptionStore.Plan, _ product: Product) -> some View {
        let isSelected = selected == plan

        return Button {
            withAnimation(.snappy(duration: 0.2)) { selected = plan }
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                Text(plan.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(isSelected ? Theme.meadowGreen : .secondary)

                Text(product.displayPrice)
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .tracking(-0.5)
                    .foregroundStyle(isSelected ? Color.primary : .secondary)

                if let saving = savingLabel(for: plan) {
                    Text(saving)
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Theme.meadowGreen.opacity(0.2), in: Capsule())
                }

                Spacer(minLength: 0)

                Text(product.introOfferLabel ?? billingLabel(for: plan))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, minHeight: 132, alignment: .topLeading)
            .padding(14)
            .background {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(isSelected ? Theme.meadowGreen : Color.secondary.opacity(0.3),
                            lineWidth: isSelected ? 2 : 1)
            }
            .overlay(alignment: .topTrailing) {
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title3)
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.white, Theme.meadowGreen)
                        .offset(x: 6, y: -6)
                }
            }
        }
        .buttonStyle(.plain)
    }

    private func billingLabel(for plan: SubscriptionStore.Plan) -> String {
        plan == .monthly ? "Billed monthly" : "Billed yearly"
    }

    /// Real arithmetic from the loaded prices — never a hardcoded claim.
    private func savingLabel(for plan: SubscriptionStore.Plan) -> String? {
        guard plan == .yearly,
              let monthly = model.subscriptions.product(for: .monthly),
              let yearly = model.subscriptions.product(for: .yearly) else { return nil }
        let twelveMonths = monthly.price * 12
        guard twelveMonths > yearly.price else { return nil }
        let percent = ((twelveMonths - yearly.price) / twelveMonths) * 100
        return "Save \(Int(truncating: percent as NSDecimalNumber))%"
    }

    // MARK: - Purchase

    private var purchaseButton: some View {
        let product = model.subscriptions.product(for: selected)
        let hasTrial = product?.introOfferLabel != nil

        return VStack(spacing: 10) {
            Button {
                Task { await purchase() }
            } label: {
                HStack(spacing: 6) {
                    if isPurchasing {
                        ProgressView().controlSize(.small).tint(.white)
                    }
                    Text(isPurchasing ? "Confirming…"
                         : hasTrial ? "Start free trial" : "Subscribe")
                        .font(.headline)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.meadowGreen)
            .controlSize(.large)
            .disabled(product == nil || isPurchasing)

            // Say the recurring price plainly, right next to the button.
            if let product {
                Text(renewalNote(product))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
    }

    private func renewalNote(_ product: Product) -> String {
        let base = "Renews at \(product.pricePerPeriodLabel) until cancelled. Cancel anytime in Settings."
        if let intro = product.introOfferLabel {
            return "\(intro), then \(base.lowercased())"
        }
        return base
    }

    private var legal: some View {
        // App Review requires both links on any screen that sells a
        // subscription (Guideline 3.1.2).
        HStack(spacing: 14) {
            Link("Terms of Use", destination: URL(string: "https://sheepjet.net/meadow/terms")!)
            Text("·").foregroundStyle(.tertiary)
            Link("Privacy Policy", destination: URL(string: "https://sheepjet.net/meadow/privacy")!)
        }
        .font(.caption2)
        .foregroundStyle(.secondary)
        .padding(.top, 18)
    }

    private func purchase() async {
        isPurchasing = true
        defer { isPurchasing = false }
        do {
            switch try await model.subscriptions.purchase(selected) {
            case .subscribed:
                model.toasts.show("Welcome to Meadow+", symbol: "checkmark.seal.fill")
                dismiss()
            case .pending:
                model.toasts.show("Waiting on approval from your Apple account", symbol: "clock")
            case .cancelled:
                break
            }
        } catch {
            failure = error.localizedDescription
        }
    }

    private func restore() async {
        isRestoring = true
        defer { isRestoring = false }
        do {
            try await model.subscriptions.restore()
            if model.isPremium {
                model.toasts.show("Meadow+ restored", symbol: "checkmark.seal.fill")
                dismiss()
            } else {
                failure = "No active Meadow+ subscription was found on this Apple Account."
            }
        } catch {
            failure = error.localizedDescription
        }
    }
}
