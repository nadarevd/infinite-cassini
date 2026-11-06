import SwiftUI
import StoreKit

/// Settings › Meadow+ (Figma 554:26911 trial, 554:27015 founding, 554:27141
/// free). Apple owns plan changes, cancellation and refunds, so this screen
/// reports and hands off (`manageSubscriptionsSheet`); the founding card and
/// the badge switch are Meadow's own.
struct PlusSettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var showManage = false
    @State private var purchase = PlusPurchase()
    @State private var showSkins = false

    private var store: SubscriptionStore { model.subscriptions }
    private var plus: PlusMembership? { model.plus }

    typealias Shape = PlusDisplay.Shape

    /// Which of the three frames to draw. Pure on its inputs.
    static func shape(_ plus: PlusMembership?, storeKitActive: Bool, storeKitRefused: Bool = false,
                      now: Date = .now) -> Shape {
        PlusDisplay(server: plus, storeKitActive: storeKitActive, storeKitPlan: nil,
                    storeKitRefused: storeKitRefused, now: now).shape
    }

    /// The one refused-aware reading, shared with the Settings row.
    private var display: PlusDisplay { model.plusDisplay }
    private var shape: Shape { display.shape }

    var body: some View {
        List {
            Section { header }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 0, trailing: 4))
            switch shape {
            case .founding: foundingSections
            case .paid: paidSections
            case .free: freeSections
            }
            if shape != .free { accountSection }
        }
        .listSectionSpacing(20)
        .navigationTitle("Meadow+")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .task {
            if model.sellsPlus { await store.load() }
            await model.refreshPlus()
        }
        .refreshable { await model.refreshPlus() }
        .manageSubscriptionsSheet(isPresented: $showManage)
        // The sheet runs in process: closing it is no trip to the background.
        .onChange(of: showManage) { _, open in
            guard !open else { return }
            Task {
                await store.refreshEntitlement()
                await model.refreshPlusAfterRenewalChange()
            }
        }
        .plusPurchaseAlert(purchase)
        .sheet(isPresented: $showSkins) { MarkerSkinPicker() }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 20) {
            if let kind = headerBadge { PlusBadge(kind: kind, size: 64) }
            VStack(alignment: .leading, spacing: 2) {
                Text(headerTitle).font(.title2.bold()).foregroundStyle(Meadow.ink)
                Text(headerSubtitle).font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("plus.header")
    }

    private var headerBadge: PlusBadgeKind? {
        switch shape {
        case .founding: return .founding
        case .paid: return .plus
        case .free: return nil
        }
    }

    private var headerTitle: String {
        switch shape {
        case .founding: return "Founding member"
        case .paid: return "Meadow+ \(planTitle ?? "")".trimmingCharacters(in: .whitespaces)
        case .free: return "Meadow+"
        }
    }

    private var headerSubtitle: String {
        switch shape {
        case .founding: return "Meadow+ is yours, no charge"
        case .free: return "You’re on the free plan"
        case .paid:
            guard let date = expiry else { return "Active" }
            let day = date.formatted(.dateTime.day().month(.wide))
            if inTrial { return "Free trial until \(day)" }
            return willRenew ? "Renews \(day)" : "Ends \(day)"
        }
    }

    private var planTitle: String? { display.planTitle }
    /// The server lags a fresh purchase: free or lapsed there while StoreKit
    /// already has an active subscription it may speak for. StoreKit's dates
    /// win until it agrees.
    private var serverIsStale: Bool { display.storeKitLeads }
    private var expiry: Date? { serverIsStale ? store.expirationDate : plus?.expiresAt ?? store.expirationDate }
    private var inTrial: Bool { serverIsStale ? store.isInIntroOffer : plus?.inTrial ?? store.isInIntroOffer }
    private var willRenew: Bool {
        PlusRenewalRule.willRenew(server: plus?.willRenew,
                                  storeKitSpeaks: store.isSubscribed && !model.isStoreKitPlusRefused,
                                  storeKitLeads: serverIsStale, storeKitWillRenew: store.willAutoRenew)
    }

    // MARK: - Founding

    @ViewBuilder private var foundingSections: some View {
        Section {
            VStack(alignment: .leading, spacing: 2) {
                Text("Founding Meadow+").font(.headline).foregroundStyle(Meadow.ink)
                Text(foundingLine).font(.subheadline).foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
            Link("Read the promise", destination: MeadowPlusContract.promiseURL)
                .foregroundStyle(Meadow.link)
        } footer: {
            Text("You joined before Meadow+ went on sale, so you keep Meadow+ for as long as Meadow offers it.")
        }
        // Nothing to restore through until StoreKit is listening.
        if store.isStarted { Section { restoreButton } }
    }

    /// "Founding member #142 · Joined 3 March 2026", the contract's wording.
    private var foundingLine: String {
        var parts: [String] = []
        if let number = plus?.foundingNumber { parts.append("Founding member #\(number)") }
        if let since = plus?.foundingSince ?? model.me?.joinedAt {
            parts.append("Joined \(since.formatted(.dateTime.day().month(.wide).year()))")
        }
        return parts.joined(separator: " · ")
    }

    // MARK: - Paid

    @ViewBuilder private var paidSections: some View {
        Section {
            manageRow("Plan", value: planTitle ?? "Meadow+")
            if let expiry { manageRow(willRenew ? "Renews" : "Ends", value: renewLine(expiry)) }
            Button("Manage Subscription") { showManage = true }
                .foregroundStyle(Meadow.link)
            restoreButton
        } header: {
            Text("Your plan")
        } footer: {
            Text("Changes, cancelling and refunds happen in your Apple account.")
        }
    }

    /// A row that opens Apple's subscription sheet, drawn like a link row.
    private func manageRow(_ title: String, value: String) -> some View {
        Button { showManage = true } label: {
            HStack {
                Text(title).foregroundStyle(Meadow.ink)
                Spacer()
                Text(value).foregroundStyle(.secondary)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
        }
        .accessibilityHint("Opens your Apple subscriptions")
    }

    private func renewLine(_ date: Date) -> String {
        let day = date.formatted(.dateTime.day().month(.abbreviated))
        guard willRenew, let price = renewalPrice else { return day }
        return "\(day) · \(price)"
    }

    private var renewalPrice: String? {
        display.productID
            .flatMap(SubscriptionStore.Plan.init(rawValue:))
            .flatMap { store.offer(for: $0)?.displayPrice }
    }

    // MARK: - Free

    @ViewBuilder private var freeSections: some View {
        Section {
            LabeledContent("Planting", value: "3 a day · 10 a week")
            LabeledContent("Seeds last", value: "5 days")
            LabeledContent("Auto-plant", value: "3 a week")
        } header: {
            Text("Your plan")
        } footer: {
            if model.freeLimitsPending { Text(PlantingAllowance.pendingFooter) }
        }
        if model.sellsPlus {
            Section {
                PlusPrimaryButton(title: "See Meadow+") { model.presentPaywall(.browsing) }
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
        }
        Section { restoreButton }
    }

    // MARK: - Shared

    private var restoreButton: some View {
        Button(purchase.isBusy ? "Restoring…" : "Restore Purchases") {
            Task { _ = await purchase.restore(model: model) }
        }
        .foregroundStyle(Meadow.link)
        .disabled(purchase.isBusy)
        .accessibilityIdentifier("plus.restore")
    }

    /// What membership includes, linked to where each one is set: the
    /// switches themselves live with the settings people look for them in.
    private var accountSection: some View {
        Section {
            SettingsNavRow(title: "Background auto-plant", icon: .sprout,
                           value: model.settings.backgroundAutoPlant ? "On" : "Off") { PlantingSettingsView() }
            SettingsButtonRow(title: "Season skin", icon: .palette,
                              value: MarkerSkinCatalog.bundled.definition(for: model.me?.markerSkin ?? .matte).name) {
                showSkins = true
            }
        } header: {
            Text("Included")
        } footer: {
            Text("Background auto-plant lives in Planting & collecting. Badges and season skins live in Cosmetics.")
        }
    }
}
