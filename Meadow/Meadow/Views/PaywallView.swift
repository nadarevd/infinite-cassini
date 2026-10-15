import SwiftUI
import StoreKit

/// Meadow+ paywall. Real StoreKit purchases; Apple owns the payment sheet.
///
/// Full-bleed photography with the offer stacked over it, and the headline
/// driven by whatever the user just tried to do — so it reads as an answer to
/// their action rather than an ad.
struct PaywallView: View {
    var reason: PaywallReason = .browsing

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    /// Monthly, not yearly. The introductory offer can only sit on one plan in
    /// a subscription group, it sits on this one, and leading with the plan
    /// that hides it means nobody ever sees the price that was meant to open
    /// the door.
    @State private var selected: SubscriptionStore.Plan = .monthly
    @State private var isPurchasing = false
    @State private var isRestoring = false
    @State private var failure: String?

    /// What Meadow+ actually changes. Ordered by how much people care.
    /// Written from the planter's side, not the feature list's. Each line says
    /// what somebody gets to *do*, and the limit is named only where removing
    /// it is the point.
    private let perks = [
        "Plant as often as you want, with no limit",
        // No free-tier number: it is changing (7 days now, 5 at launch).
        "Your seeds live \(Int(GameRules.premiumSeedLifetime / 86400)) days, long enough to grow",
        "Export your garden to an Apple Music playlist",
        "Your whole walking history — month, 6 months, a year",
        "Gold, Neon and Vinyl markers, and the + beside your name",
    ]

    private var store: SubscriptionStore { model.subscriptions }

    var body: some View {
        NavigationStack {
            // GeometryReader reports the safe-area-inset size, and the backdrop
            // is attached as a `.background` so ignoring the safe area can't
            // drag content up under the status bar.
            GeometryReader { geo in
                ScrollView {
                    VStack(spacing: 0) {
                        logoLockup

                        Text(reason.headline)
                            .font(.title3.weight(.medium))
                            .foregroundStyle(.white)
                            .shadow(color: .black.opacity(0.7), radius: 8, y: 1)
                            .multilineTextAlignment(.center)
                            .padding(.top, 10)
                            .padding(.horizontal, 12)

                        // Lets the photograph carry the middle of the screen.
                        // It expands because the frame below is bounded.
                        Spacer(minLength: 24)

                        perkList.padding(.bottom, 20)
                        plans.padding(.bottom, 16)
                        callToAction
                        legal
                    }
                    .padding(.horizontal, 22)
                    .frame(minHeight: geo.size.height, alignment: .top)
                }
                // Only scrolls on phones where the offer genuinely overflows.
                .scrollBounceBehavior(.basedOnSize)
            }
            .background { backdrop }
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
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
        }
        .preferredColorScheme(.dark)
        // Past this size the offer stops fitting anywhere sensible; the copy
        // stays legible and the layout stays intact.
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .task { await store.load() }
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

    // MARK: - Background

    private var backdrop: some View {
        ZStack {
            if let photo = UIImage(named: "PaywallBackground") {
                Image(uiImage: photo)
                    .resizable()
                    .scaledToFill()
            } else {
                // Brand gradient stands in, so a missing asset is never a
                // broken screen.
                LinearGradient(colors: [Theme.deepGreen, .black],
                               startPoint: .top, endPoint: .bottom)
            }

            // The copy has to stay legible over the photograph, and the plan
            // rows need a solid-feeling base. Heavier when the system asks for
            // reduced transparency.
            LinearGradient(
                stops: [
                    .init(color: .black.opacity(reduceTransparency ? 0.88 : 0.72), location: 0.00),
                    .init(color: .black.opacity(reduceTransparency ? 0.62 : 0.28), location: 0.30),
                    .init(color: .black.opacity(reduceTransparency ? 0.92 : 0.80), location: 0.62),
                    .init(color: .black.opacity(0.97), location: 0.82),
                ],
                startPoint: .top, endPoint: .bottom)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private var logoLockup: some View {
        Group {
            if let logo = UIImage(named: "MeadowLogoPlus") {
                Image(uiImage: logo)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: 240, maxHeight: 46)
                .shadow(color: .black.opacity(0.5), radius: 10, y: 2)
            } else {
                // Icon + text fallback keeps the screen shippable if the
                // vector ever fails to load.
                HStack(spacing: 10) {
                    if let icon = UIImage(named: "MeadowLogoIcon") {
                        Image(uiImage: icon)
                            .resizable()
                            .scaledToFit()
                            .frame(height: 34)
                    } else {
                        Image(systemName: "music.note").font(.system(size: 28, weight: .bold))
                    }
                    Text("meadow +")
                        .font(.system(size: 32, weight: .semibold, design: .rounded))
                }
                .foregroundStyle(Theme.meadowGreen)
            }
        }
        .accessibilityLabel("Meadow Plus")
    }

    private var perkList: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(perks, id: \.self) { perk in
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Image(systemName: "checkmark")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(Theme.meadowGreen)
                        .shadow(color: .black.opacity(0.7), radius: 6, y: 1)
                    Text(perk)
                        .font(.subheadline)
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.7), radius: 6, y: 1)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .accessibilityElement(children: .combine)
            }

            // The positioning line, and the one thing the list cannot say:
            // nothing is being taken away from people who do not pay.
            Text("Collecting is free forever. Meadow+ is for the people who leave the songs.")
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.7))
                .shadow(color: .black.opacity(0.7), radius: 6, y: 1)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Plans

    @ViewBuilder
    private var plans: some View {
        if store.isLoading, store.products.isEmpty {
            ProgressView()
                .tint(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
        } else if store.products.isEmpty {
            VStack(spacing: 10) {
                Text(store.unavailableReason ?? "Plans couldn't be loaded right now.")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.7))
                    .multilineTextAlignment(.center)
                Button("Try again") { Task { await store.load() } }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.meadowGreen)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
        } else {
            VStack(spacing: 14) {
                ForEach(SubscriptionStore.Plan.allCases) { plan in
                    if let product = store.product(for: plan) {
                        planRow(plan, product)
                    }
                }
            }
        }
    }

    private func planRow(_ plan: SubscriptionStore.Plan, _ product: Product) -> some View {
        let isSelected = selected == plan
        let detail = detailLine(for: plan, product)

        return Button {
            withAnimation(.snappy(duration: 0.18)) { selected = plan }
        } label: {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text(plan.title).font(.title3.weight(.bold))
                        Text(product.pricePerPeriodLabel).font(.title3.weight(.semibold))
                    }
                    .foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)

                    if let detail {
                        Text(detail.text)
                            .font(.subheadline)
                            .foregroundStyle(detail.highlighted
                                             ? Theme.meadowGreen : .white.opacity(0.55))
                    }
                }

                Spacer(minLength: 0)

                ZStack {
                    Circle()
                        .strokeBorder(.white.opacity(isSelected ? 0 : 0.55), lineWidth: 1.5)
                        .background(Circle().fill(isSelected ? .white : .clear))
                        .frame(width: 28, height: 28)
                    if isSelected {
                        Image(systemName: "checkmark")
                            .font(.footnote.weight(.black))
                            .foregroundStyle(.black)
                    }
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isPurchasing)
        // Reads as a radio button rather than five separate labels.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(plan.title), \(product.pricePerPeriodLabel)\(detail.map { ", \($0.text)" } ?? "")")
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    /// Second line of a plan row: the offer if there is one, otherwise how it
    /// bills. Savings are computed from live prices, never hardcoded — so a
    /// price change can't turn the claim into a lie.
    private func detailLine(for plan: SubscriptionStore.Plan,
                            _ product: Product) -> (text: String, highlighted: Bool)? {
        let intro = product.introOfferLabel
        guard plan == .yearly else {
            return (intro ?? "Billed monthly", false)
        }
        var parts: [String] = []
        if let saving = savingLabel() { parts.append(saving) }
        parts.append(intro ?? "Billed yearly")
        return (parts.joined(separator: " · "), true)
    }

    private func savingLabel() -> String? {
        guard let monthly = store.product(for: .monthly),
              let yearly = store.product(for: .yearly) else { return nil }
        let twelveMonths = monthly.price * 12
        guard twelveMonths > yearly.price else { return nil }
        let percent = ((twelveMonths - yearly.price) / twelveMonths) * 100
        return "Save \(Int(truncating: percent as NSDecimalNumber))%"
    }

    // MARK: - Purchase

    @ViewBuilder
    private var callToAction: some View {
        if model.isPremium {
            Label("You're a Meadow+ member", systemImage: "checkmark.seal.fill")
                .font(.headline)
                .foregroundStyle(Theme.meadowGreen)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 17)
        } else {
            let product = store.product(for: selected)
            // The offer is a paid first month now, not a trial, so the button
            // must not promise "free".
            let hasIntroOffer = product?.introOfferLabel != nil
            let introPrice = product?.subscription?.introductoryOffer
                .map { $0.paymentMode == .freeTrial ? "free" : $0.displayPrice }

            VStack(spacing: 10) {
                Button {
                    Task { await purchase() }
                } label: {
                    HStack(spacing: 8) {
                        if isPurchasing {
                            ProgressView().controlSize(.small).tint(.white)
                        }
                        Text(isPurchasing ? "Confirming…"
                             : hasIntroOffer ? "Start for \(introPrice ?? "less")" : "Subscribe")
                            .font(.title3.weight(.semibold))
                        if !isPurchasing {
                            Image(systemName: "chevron.right").font(.subheadline.weight(.bold))
                        }
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 17)
                    .background(Theme.meadowGreen, in: Capsule())
                }
                .buttonStyle(.plain)
                .disabled(product == nil || isPurchasing)
                .opacity(product == nil ? 0.5 : 1)

                // The recurring price, stated plainly, next to the button.
                if let product {
                    Text(renewalNote(product))
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.55))
                        .multilineTextAlignment(.center)
                }
            }
        }
    }

    private func renewalNote(_ product: Product) -> String {
        if let intro = product.introOfferLabel {
            return "\(intro), then \(product.pricePerPeriodLabel). Cancel anytime in Settings."
        }
        return "Renews at \(product.pricePerPeriodLabel) until cancelled. Cancel anytime in Settings."
    }

    private var legal: some View {
        // App Review requires both links on any screen selling a subscription
        // (Guideline 3.1.2).
        HStack(spacing: 12) {
            Link("Terms of Use", destination: URL(string: "\(APIConfig.webURL)/terms")!)
            Text("·").foregroundStyle(.white.opacity(0.3))
            Link("Privacy Policy", destination: URL(string: "\(APIConfig.webURL)/privacy")!)
        }
        .font(.caption2)
        .foregroundStyle(.white.opacity(0.5))
        .padding(.top, 12)
        .padding(.bottom, 4)
    }

    private func purchase() async {
        isPurchasing = true
        defer { isPurchasing = false }
        do {
            switch try await store.purchase(selected) {
            case .subscribed:
                model.toasts.show("Welcome to Meadow+", symbol: "checkmark.seal.fill")
                dismiss()
            case .pending:
                model.toasts.show("Waiting on approval from your Apple Account", symbol: "clock")
            case .cancelled:
                break   // The user said no; don't nag.
            }
        } catch {
            failure = error.localizedDescription
        }
    }

    private func restore() async {
        isRestoring = true
        defer { isRestoring = false }
        do {
            try await store.restore()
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
