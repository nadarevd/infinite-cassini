import SwiftUI
import StoreKit

/// The full Meadow+ paywall (Figma 552:1530 dark, 552:1625 light, 554:29125
/// accessibility sizes): your seeds blooming on a hill, free against Meadow+,
/// and a purchase dock with yearly selected, its trial, the renewal terms by
/// the button, Restore, Terms and Privacy (Guideline 3.1.2).
struct PaywallView: View {
    var reason: PaywallReason = .browsing

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    /// Yearly first: it carries the free week and the better price.
    @State private var selected: SubscriptionStore.Plan = .yearly
    @State private var purchase = PlusPurchase()

    private var store: SubscriptionStore { model.subscriptions }
    private var large: Bool { typeSize.isAccessibilitySize }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if !large {
                    PlusHeroField(artwork: heroArtwork, skin: model.me?.markerSkin ?? .matte,
                                  shape: model.me?.markerShape ?? .circle)
                        .frame(height: 236)
                }
                content
                    .padding(.horizontal, 24)
                    .padding(.top, large ? 96 : 16)
                    .padding(.bottom, 24)
            }
        }
        .ignoresSafeArea(edges: .top)
        .scrollBounceBehavior(.basedOnSize)
        .background(Meadow.Pollen.paper)
        .safeAreaInset(edge: .bottom, spacing: 0) { dock }
        .overlay(alignment: .topTrailing) { closeButton }
        .task { await store.load() }
        .onChange(of: model.isPremium) { _, member in if member { dismiss() } }
        .plusPurchaseAlert(purchase)
    }

    // MARK: - Content

    private var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            PlusWordmark(height: 24)
            Text(reason.headline)
                .font(.title.bold())
                .foregroundStyle(Meadow.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 10)
                .padding(.bottom, 6)
                .accessibilityAddTraits(.isHeader)
            PlusComparison(large: large)
            if large {
                plans.padding(.top, 20)
                if let copy = offer { disclosure(copy).padding(.top, 12) }
                PlusLegalLinks(purchase: purchase).padding(.top, 12)
            }
        }
    }

    /// Your own covers, newest planting first, then your collection.
    private var heroArtwork: [URL?] {
        Array((model.plantedSeeds + model.collectedSeeds).map(\.track.artworkURL).prefix(4))
    }

    // MARK: - Dock

    @ViewBuilder private var dock: some View {
        if model.plus?.status == .founding {
            // Founding members never need to buy (042): say so, and offer
            // nothing to pay for.
            Text("You’re a founding member. Meadow+ is yours, no charge.")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Meadow.ink)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(20)
                .background(.bar)
        } else {
            purchaseDock
        }
    }

    private var purchaseDock: some View {
        VStack(spacing: 10) {
            if large {
                if let copy = offer {
                    Text(copy.shortDisclosure)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
            } else {
                plans
            }
            PlusPrimaryButton(title: offer?.button ?? "Subscribe", isBusy: purchase.isBusy) {
                Task { if await purchase.buy(selected, model: model) { dismiss() } }
            }
            .disabled(store.offer(for: selected) == nil)
            if !large {
                if let copy = offer { disclosure(copy) }
                PlusLegalLinks(purchase: purchase)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 14)
        .padding(.bottom, 8)
        .background(.bar)
        .overlay(alignment: .top) { Divider() }
    }

    private var offer: PlusOfferCopy? {
        store.offer(for: selected)?.copy
    }

    private func disclosure(_ copy: PlusOfferCopy) -> some View {
        Text(copy.disclosure)
            .font(.caption)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var plans: some View {
        if !store.hasOffers {
            VStack(spacing: 8) {
                if store.isLoading {
                    ProgressView()
                } else {
                    Text(store.unavailableReason ?? "Plans couldn't be loaded right now.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    Button("Try again") { Task { await store.load() } }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Meadow.link)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 80)
        } else {
            let layout = large ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
            layout {
                ForEach(SubscriptionStore.Plan.allCases) { plan in
                    if let offer = store.offer(for: plan) {
                        PlanCard(offer: offer, isSelected: selected == plan) { selected = plan }
                    }
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Plans")
        }
    }

    private var closeButton: some View {
        Button { dismiss() } label: {
            Image(systemName: "xmark")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Meadow.ink)
                .frame(width: 36, height: 36)
                .glassEffect(.regular, in: Circle())
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Close")
        .padding(.trailing, 12)
        .padding(.top, 4)
    }
}

/// Free against Meadow+ (the Figma's five rows). At accessibility sizes each
/// row stacks, as 554:29125 draws it.
struct PlusComparison: View {
    var large: Bool

    static let rows: [(feature: String, free: String, plus: String)] = [
        ("Planting", "3 a day", "No daily limit"),
        ("Seeds last", "5 days", "30 days"),
        ("Auto-plant", "3 a week", "Also in the background"),
        ("Stats", "This week", "Every week, every year"),
        ("Skins", "Earned", "Earned + season skins"),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !large {
                HStack(spacing: 0) {
                    Text(verbatim: " ").frame(width: 92, alignment: .leading)
                    Text("Free").frame(width: 80, alignment: .leading).foregroundStyle(.secondary)
                    Text("Meadow+").foregroundStyle(Meadow.Pollen.ink)
                    Spacer(minLength: 0)
                }
                .font(.caption.weight(.semibold))
                .padding(.top, 10)
                .padding(.bottom, 6)
                .accessibilityHidden(true)
            }
            ForEach(Self.rows, id: \.feature) { row in
                Divider()
                Group {
                    if large {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(row.feature).font(.title3.weight(.semibold))
                            Text("Free: \(row.free)").foregroundStyle(.secondary)
                            Text("Meadow+: \(row.plus)")
                        }
                        .padding(.vertical, 10)
                    } else {
                        HStack(alignment: .firstTextBaseline, spacing: 0) {
                            Text(row.feature).frame(width: 92, alignment: .leading)
                            Text(row.free).foregroundStyle(.secondary).frame(width: 80, alignment: .leading)
                            Text(row.plus).fontWeight(.semibold)
                            Spacer(minLength: 0)
                        }
                        .font(.subheadline)
                        .padding(.vertical, 9)
                    }
                }
                .foregroundStyle(Meadow.ink)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(row.feature). Free: \(row.free). Meadow Plus: \(row.plus).")
            }
        }
    }
}

/// One plan as a card in the radio group: selected wears a 2 pt green rim.
private struct PlanCard: View {
    var offer: PlusPlanOffer
    var isSelected: Bool
    var select: () -> Void

    var body: some View {
        let copy = offer.copy
        Button(action: select) {
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(offer.plan.title).font(.subheadline.weight(.semibold))
                    Spacer(minLength: 4)
                    if let tag = copy.trialTag {
                        Text(tag)
                            .font(.caption2.bold())
                            .foregroundStyle(Meadow.Pollen.onFill)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(Meadow.Pollen.fill, in: RoundedRectangle(cornerRadius: 6))
                    }
                }
                Text(offer.displayPrice).font(.title3.bold())
                Text(offer.monthlyEquivalent ?? copy.perPeriod)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .foregroundStyle(Meadow.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(Meadow.Pollen.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(isSelected ? Meadow.accent : Color(.separator), lineWidth: isSelected ? 2 : 1)
            }
            .contentShape(RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([offer.plan.title, offer.displayPrice, copy.perPeriod, copy.trialTag]
            .compactMap { $0 }.joined(separator: ", "))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}
