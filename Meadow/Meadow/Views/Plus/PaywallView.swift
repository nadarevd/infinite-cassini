import SwiftUI
import StoreKit

/// The full Meadow+ paywall, "Paywalls v2 · sky" (Figma `Meadow/Meadow+`,
/// 581:4092 light, 581:4248 dark, 584:6251 accessibility sizes): the
/// welcome's sky cropped 110 pt higher with the rosette floating in it, the
/// headline, five benefits with quiet "Free" notes, the plans with yearly
/// selected, the one green button, and the renewal terms above Restore,
/// Terms and Privacy (Guideline 3.1.2). Founding members get "Meadow+ is
/// yours." (581:4409 / 581:4553) and nothing to buy.
struct PaywallView: View {
    var reason: PaywallReason = .browsing

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.colorScheme) private var scheme

    /// Yearly first: it carries the free week and the better price.
    @State private var selected: SubscriptionStore.Plan = .yearly
    @State private var purchase = PlusPurchase()

    private var store: SubscriptionStore { model.subscriptions }
    private var large: Bool { typeSize.isAccessibilitySize }
    private var isFounding: Bool { model.plus?.status == .founding }

    var body: some View {
        GeometryReader { proxy in
            let unit = proxy.size.width / 402
            ZStack(alignment: .top) {
                Meadow.PlusSky.page.ignoresSafeArea()
                ScrollView {
                    Group {
                        if isFounding { foundingContent } else { content }
                    }
                    .frame(maxWidth: .infinity)
                    // The AX3 frame (584:6251) tops out here; past it the
                    // pinned bar would cover the list.
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                    .padding(.top, (isFounding ? 336 : large ? 240 : 252) * unit)
                    .padding(.horizontal, isFounding || !large ? 32 : 24)
                    .padding(.bottom, 24)
                    .background(alignment: .top) {
                        PlusSky(founding: isFounding).offset(y: (isFounding ? -50 : -110) * unit)
                    }
                }
                .ignoresSafeArea(edges: .top)
                .scrollBounceBehavior(.basedOnSize)
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if isFounding { doneBar } else if large { pinnedBar } else { dock }
                }
                // Deep blue under the status bar, as on the welcome.
                LinearGradient(colors: [SkyMarkers.scrim(scheme), SkyMarkers.scrim(scheme).opacity(0)],
                               startPoint: .top, endPoint: .bottom)
                    .frame(height: 64)
                    .ignoresSafeArea(edges: .top)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .overlay(alignment: .topTrailing) { closeButton }
        }
        .task { await store.load() }
        .onChange(of: model.isPremium) { _, member in if member && !isFounding { dismiss() } }
        .plusPurchaseAlert(purchase)
    }

    // MARK: - Content

    private var content: some View {
        return VStack(alignment: large ? .leading : .center, spacing: 0) {
            PlusSkyText.serif(reason.headline)
                .scaledFont(36, design: .serif, relativeTo: .largeTitle)
                .tracking(-0.5)
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .accessibilityAddTraits(.isHeader)
            Text("Seeds that last a month, wherever you walk.")
                .scaledFont(16, relativeTo: .body)
                .foregroundStyle(Meadow.PlusSky.secondary)
                .padding(.top, 10)
            PlusBenefits(showsFree: true, large: large, limitsPending: model.freeLimitsPending)
                .padding(.top, large ? 20 : 23)
            if large {
                plans.padding(.top, 20)
                if let copy = offer { disclosure(copy).padding(.top, 16) }
                PlusLegalLinks(purchase: purchase, tint: Meadow.PlusSky.secondary).padding(.top, 12)
            }
        }
        .multilineTextAlignment(large ? .leading : .center)
        .foregroundStyle(Meadow.PlusSky.ink)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var foundingContent: some View {
        VStack(spacing: 0) {
            PlusSkyText.serif(SerifLine("Meadow+ is ", accent: "yours", tail: "."))
                .scaledFont(36, design: .serif, relativeTo: .largeTitle)
                .tracking(-0.5)
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                .accessibilityAddTraits(.isHeader)
            Text("You were here from the start. Everything is included for as long as Meadow offers it.")
                .scaledFont(16, relativeTo: .body)
                .foregroundStyle(Meadow.PlusSky.secondary)
                .padding(.top, 10)
                .padding(.horizontal, 8)
            PlusBenefits(showsFree: false, large: large)
                .padding(.top, 30)
            if let since = foundingSince {
                Text("Founding member since \(since.formatted(.dateTime.month(.wide).year()))")
                    .scaledFont(18, design: .serif, relativeTo: .body)
                    .italic()
                    .foregroundStyle(Meadow.PlusSky.tertiary)
                    .padding(.top, 10)
            }
        }
        .multilineTextAlignment(.center)
        .foregroundStyle(Meadow.PlusSky.ink)
        .fixedSize(horizontal: false, vertical: true)
    }

    /// The day you joined Meadow; the founding grant's date only while the
    /// profile has not loaded.
    private var foundingSince: Date? { model.me?.joinedAt ?? model.plus?.foundingSince }

    // MARK: - Purchase

    /// Default sizes: plans, the button, the terms and the links, always on
    /// the first screen (3.1.2).
    private var dock: some View {
        VStack(spacing: 0) {
            plans
            if let copy = offer { billed(copy).padding(.top, 14) }
            cta.padding(.top, 10)
            if let copy = offer { disclosure(copy).padding(.top, 12) }
            PlusLegalLinks(purchase: purchase, tint: Meadow.PlusSky.secondary).padding(.top, 11)
        }
        .padding(.horizontal, 32)
        .padding(.top, 10)
        .padding(.bottom, 22)
        .background(Meadow.PlusSky.page)
    }

    /// Accessibility sizes (584:6251): the price and the button stay pinned
    /// while everything else scrolls under them.
    private var pinnedBar: some View {
        VStack(spacing: 12) {
            if let copy = offer { billed(copy) }
            cta
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .padding(.horizontal, 24)
        .padding(.top, 34)
        .padding(.bottom, 8)
        .background {
            LinearGradient(stops: [.init(color: Meadow.PlusSky.page.opacity(0), location: 0),
                                   .init(color: Meadow.PlusSky.page, location: 0.18)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea(edges: .bottom)
        }
    }

    /// Founding: nothing to buy, so the button is a neutral Done.
    private var doneBar: some View {
        Button { dismiss() } label: {
            Text("Done")
                .scaledFont(17, weight: .semibold, relativeTo: .headline)
                .foregroundStyle(Meadow.PlusSky.page)
                .frame(maxWidth: .infinity, minHeight: 56)
                .background(Meadow.PlusSky.ink, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.pressable)
        .padding(.horizontal, 32)
        .padding(.bottom, 24)
    }

    private var cta: some View {
        PlusPrimaryButton(title: offer?.button ?? "Subscribe", isBusy: purchase.isBusy,
                          fill: Meadow.PlusSky.cta, height: large ? 72 : 56) {
            Task { if await purchase.buy(selected, model: model) { dismiss() } }
        }
        .disabled(store.offer(for: selected) == nil)
    }

    private var offer: PlusOfferCopy? {
        store.offer(for: selected)?.copy
    }

    /// The price billed for the selected plan, right above the button.
    private func billed(_ copy: PlusOfferCopy) -> some View {
        Text(copy.barLine)
            .scaledFont(17, weight: .semibold, relativeTo: .headline)
            .foregroundStyle(Meadow.PlusSky.ink)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func disclosure(_ copy: PlusOfferCopy) -> some View {
        Text(copy.disclosure)
            .scaledFont(11, relativeTo: .caption2)
            .lineSpacing(2)
            .foregroundStyle(Meadow.PlusSky.tertiary)
            .multilineTextAlignment(large ? .leading : .center)
            .frame(maxWidth: .infinity, alignment: large ? .leading : .center)
            .padding(.horizontal, large ? 0 : 8)
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var plans: some View {
        if !store.hasOffers {
            VStack(spacing: 8) {
                // Loading until StoreKit answers or the fetch times out
                // (15 s); then the reason and Try again, never a spinner forever.
                if store.isLoading || store.unavailableReason == nil {
                    ProgressView()
                        .accessibilityLabel("Loading plans")
                } else {
                    Text(store.unavailableReason ?? "Plans couldn't be loaded right now.")
                        .font(.footnote)
                        .foregroundStyle(Meadow.PlusSky.secondary)
                        .multilineTextAlignment(.center)
                    Button("Try again") { Task { await store.load() } }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Meadow.link)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 72)
        } else {
            let layout = large ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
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

    /// Glass, 36 pt, in a 44 pt hit area; there from the first frame.
    private var closeButton: some View {
        Button { dismiss() } label: {
            Image(systemName: "xmark")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .glassEffect(.regular.tint(.white.opacity(0.22)), in: Circle())
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Close")
        .padding(.trailing, 12)
        .padding(.top, -8)
    }
}

/// The paywall's sky: the welcome's raster with particles, petals, the two
/// markers, and the rosette (or the founding trophy) floating in the clouds
/// with a wisp in front of its base. It bobs 3 pt over 4 s; Reduce Motion
/// holds everything still.
private struct PlusSky: View {
    var founding: Bool

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        let size: CGFloat = founding ? 84 : 68
        let centre = CGPoint(x: 201, y: founding ? 214 : 218)
        SkyBackdrop(markers: SkyMarkers.paywall(scheme), fade: SkyFade(top: 280, height: 140),
                    page: Meadow.PlusSky.page, particles: SkyParticle.paywall(scheme),
                    wisps: [CGRect(x: 131, y: founding ? 234 : 230, width: 140, height: 60)],
                    isStill: reduceMotion || scenePhase != .active, height: 520) { unit, time in
            PlusBadge(kind: founding ? .founding : .plus, size: size * unit)
                .shadow(color: Color(red: 140 / 255, green: 102 / 255, blue: 26 / 255).opacity(0.28),
                        radius: 4.5, y: 10)
                .position(x: centre.x * unit, y: centre.y * unit + 3 * sin(time * 2 * .pi / 4))
        }
    }
}

/// The serif headlines with one italic word (the welcome's voice).
enum PlusSkyText {
    static func serif(_ line: SerifLine) -> Text {
        Text("\(Text(verbatim: line.lead))\(Text(verbatim: line.accent).italic())\(Text(verbatim: line.tail))")
    }
}

/// The four Meadow+ benefits (581:4217), each with a quiet trailing "Free"
/// note and hairlines between rows. At accessibility sizes the note wraps
/// under its benefit (584:6251). Founding drops the notes.
struct PlusBenefits: View {
    var showsFree: Bool
    var large: Bool
    /// The free limits are not on yet: each note says when they start.
    var limitsPending = false

    static let rows: [(benefit: String, free: String)] = [
        ("Plant without a daily limit", "3 a day"),
        ("Seeds last 30 days", "5 days"),
        ("Auto-plant in the background", "3 a week"),
        ("Stats for every year", "Day and Week")
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Self.rows.indices, id: \.self) { index in
                let row = Self.rows[index]
                if index > 0 { Meadow.PlusSky.hairline.frame(height: 0.5) }
                Group {
                    if large {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(row.benefit).scaledFont(16, weight: .semibold, relativeTo: .body)
                            if showsFree { note(row.free) }
                        }
                        .padding(.vertical, 6)
                    } else {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(row.benefit).scaledFont(16, weight: .medium, relativeTo: .body)
                            Spacer(minLength: 0)
                            if showsFree { note(row.free) }
                        }
                        .padding(.vertical, 9.5)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .multilineTextAlignment(.leading)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(showsFree
                    ? "\(row.benefit). \(PlantingAllowance.freeNote(row.free, pending: limitsPending))."
                    : row.benefit)
            }
        }
        .foregroundStyle(Meadow.PlusSky.ink)
    }

    private func note(_ free: String) -> some View {
        Text(PlantingAllowance.freeNote(free, pending: limitsPending))
            .scaledFont(14, relativeTo: .subheadline)
            .foregroundStyle(Meadow.PlusSky.tertiary)
    }
}

/// One plan in the radio group: selected wears a 1.5 pt green rim on a
/// light green tint; the other a hairline.
private struct PlanCard: View {
    var offer: PlusPlanOffer
    var isSelected: Bool
    var select: () -> Void

    var body: some View {
        let copy = offer.copy
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        Button(action: select) {
            VStack(alignment: .leading, spacing: 3) {
                // Title and savings chip, stacked when a narrow card or a
                // large text size can't fit them side by side.
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) { title; savings }
                    VStack(alignment: .leading, spacing: 2) { title; savings }
                }
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) { price; detail }
                    VStack(alignment: .leading, spacing: 2) { price; detail }
                }
                perMonth
                // The trial tag has its own line (Figma 581:4092, 90 pt cards).
                if let tag = copy.trialTag {
                    Text(tag)
                        .scaledFont(12, weight: .semibold, relativeTo: .caption)
                        .foregroundStyle(Meadow.PlusSky.trialTag)
                        .padding(.top, 3)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.85)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 16)
            .padding(.trailing, 14)
            .padding(.vertical, 13)
            .frame(minHeight: 90, alignment: .top)
            .background(isSelected ? Meadow.PlusSky.selectedTint : .clear, in: shape)
            .overlay {
                shape.strokeBorder(isSelected ? Meadow.PlusSky.cta : Meadow.PlusSky.cardEdge,
                                   lineWidth: isSelected ? 1.5 : 1)
            }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([offer.plan.title, "\(offer.displayPrice) \(copy.perPeriod)", copy.trialTag, offer.savings,
                             offer.monthlyEquivalent.map { "works out to \($0)" }]
            .compactMap { $0 }.joined(separator: ", "))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    private var title: some View {
        Text(offer.plan.title)
            .scaledFont(13, weight: .semibold, relativeTo: .footnote)
            .foregroundStyle(Meadow.PlusSky.secondary)
    }

    @ViewBuilder
    private var savings: some View {
        if let savings = offer.savings {
            Text(savings)
                .scaledFont(12, weight: .semibold, relativeTo: .caption)
                .foregroundStyle(Meadow.PlusSky.cta)
        }
    }

    private var price: some View {
        Text(offer.displayPrice)
            .scaledFont(20, weight: .semibold, relativeTo: .title3)
            .foregroundStyle(Meadow.PlusSky.ink)
    }

    /// The billing period beside the price billed ("a year"), never the
    /// per-month figure: that is secondary and smaller (`perMonth`).
    private var detail: some View {
        Text(offer.copy.perPeriod)
            .scaledFont(13, relativeTo: .footnote)
            .foregroundStyle(Meadow.PlusSky.tertiary)
    }

    @ViewBuilder
    private var perMonth: some View {
        if let monthly = offer.monthlyEquivalent {
            Text("Works out to \(monthly)")
                .scaledFont(11, relativeTo: .caption2)
                .foregroundStyle(Meadow.PlusSky.tertiary)
        }
    }
}
