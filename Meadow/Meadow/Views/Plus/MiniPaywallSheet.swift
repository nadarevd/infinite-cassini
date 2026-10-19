import SwiftUI

/// The contextual Meadow+ sheets, "Paywalls v2 · sky" (Figma 583:4333 season
/// skin, 583:5196 background auto-plant, 583:5608 stats; dark 583:5983,
/// 583:6764, 583:7094). One shape: a strip of sky with the thing you reached
/// for in the clouds, why it is Meadow+, the yearly trial, its terms, and a
/// quiet way out. Logic and copy as v1.
struct MiniPaywallSheet: View {
    var kind: MiniPaywall

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var purchase = PlusPurchase()

    private var store: SubscriptionStore { model.subscriptions }
    private var offer: PlusOfferCopy? {
        store.offer(for: .yearly)?.copy
    }

    var body: some View {
        MiniSkySheet(wisp: wisp) { unit in
            illustration(unit: unit)
        } content: {
            if case .seasonSkin = kind {
                HStack(spacing: 6) {
                    PlusBadge(kind: .plus, size: 16)
                    Text("Meadow+ skin")
                        .scaledFont(13, weight: .semibold, relativeTo: .footnote)
                        .foregroundStyle(Meadow.Pollen.ink)
                }
                .padding(.bottom, 12)
            }
            MiniSkyTitle(text: title)
            MiniSkyBody(text: message)
            if let offer {
                // The price billed, larger than anything else about money here.
                Text(offer.barLine)
                    .scaledFont(17, weight: .semibold, relativeTo: .headline)
                    .foregroundStyle(Meadow.PlusSky.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 20)
                PlusPrimaryButton(title: offer.button, isBusy: purchase.isBusy, fill: Meadow.PlusSky.cta) {
                    Task { if await purchase.buy(.yearly, model: model) { dismiss() } }
                }
                .padding(.top, 10)
                Text(offer.disclosure)
                    .scaledFont(11, relativeTo: .caption2)
                    .lineSpacing(2)
                    .foregroundStyle(Meadow.PlusSky.tertiary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)
            } else {
                unavailable.padding(.top, 22)
            }
            PlusQuietButton(title: quietTitle,
                            tint: kind.isSeasonSkin ? Meadow.link : Meadow.PlusSky.secondary) { quietAction() }
                .padding(.top, 4)
            PlusLegalLinks(purchase: purchase, tint: Meadow.PlusSky.secondary)
                .padding(.top, 4)
        }
        .task { await store.load() }
        .onChange(of: model.isPremium) { _, member in if member { dismiss() } }
        .plusPurchaseAlert(purchase)
    }

    /// Before StoreKit answers: a spinner, then (on failure or after the
    /// 15 s timeout) the reason and Try again. Never a dead button.
    @ViewBuilder private var unavailable: some View {
        VStack(spacing: 8) {
            if store.isLoading || store.unavailableReason == nil {
                ProgressView().accessibilityLabel("Loading plans")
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
    }

    // MARK: - Copy

    private var title: SerifLine {
        switch kind {
        case .seasonSkin(let skin):
            let name = MarkerSkinCatalog.bundled.definition(for: skin).name
            return SerifLine("Wear ", accent: name, tail: " with Meadow+")
        case .backgroundAutoPlant: return SerifLine("Plant while you walk, ", accent: "even with Meadow closed")
        case .stats: return SerifLine("Your whole year, ", accent: "kept")
        }
    }

    private var message: String {
        switch kind {
        case .seasonSkin:
            return "This marker comes with Meadow+ and is yours while you're a member. "
                + "Skins you earned stay yours either way."
        case .backgroundAutoPlant:
            return "With Meadow+, the song you’re playing is planted as you move, "
                + "up to \(AutoPlantRule.backgroundDailyCap) a day. A Live Activity shows each one. "
                + "Foreground auto-plant stays in your free 3 a week."
        case .stats:
            return "Meadow saves every walk, plant and collect from day one, free. "
                + "Meadow+ lets you look back by month, six months and year."
        }
    }

    private var quietTitle: String {
        switch kind {
        case .seasonSkin: return "See everything in Meadow+"
        case .backgroundAutoPlant: return "Not now"
        case .stats: return "Back to this week"
        }
    }

    private func quietAction() {
        if case .seasonSkin = kind {
            // Present after this sheet is gone: never one sheet from another.
            dismiss()
            Task {
                try? await Task.sleep(for: .seconds(0.4))
                model.presentPaywall(.browsing)
            }
        } else {
            dismiss()
        }
    }

    static func season(_ date: Date = .now) -> String {
        switch Calendar.current.component(.month, from: date) {
        case 3...5: return "Spring"
        case 6...8: return "Summer"
        case 9...11: return "Autumn"
        default: return "Winter"
        }
    }

    // MARK: - Sky

    private var wisp: CGRect? {
        switch kind {
        case .seasonSkin: return CGRect(x: 137, y: 96, width: 120, height: 56)
        case .backgroundAutoPlant: return CGRect(x: 40, y: 96, width: 110, height: 56)
        case .stats: return nil
        }
    }

    @ViewBuilder private func illustration(unit: CGFloat) -> some View {
        let shape = model.me?.markerShape ?? .circle
        switch kind {
        case .seasonSkin(let skin):
            // Your own seed wearing the skin, playing its motion as v1 did.
            MiniSkyMarker(skin: skin, shape: shape, artwork: model.me?.favoriteTrack?.artworkURL,
                          isSelected: true, origin: CGPoint(x: 167, y: 34), width: 60, unit: unit)
                .shadow(color: Color(red: 26 / 255, green: 51 / 255, blue: 102 / 255).opacity(0.25),
                        radius: 4.5, y: 10)
        case .backgroundAutoPlant:
            let covers = (model.plantedSeeds + model.collectedSeeds).map(\.track.artworkURL)
            MiniWalk(unit: unit)
            ForEach(0..<2, id: \.self) { index in
                MiniSkyMarker(skin: model.me?.markerSkin ?? .matte, shape: shape,
                              artwork: covers.indices.contains(index) ? covers[index] : nil,
                              origin: [CGPoint(x: 66, y: 62), CGPoint(x: 190, y: 32)][index], width: 40, unit: unit)
            }
            MiniLocationDot().position(x: 306 * unit, y: 71 * unit)
        case .stats:
            MiniYearLine(unit: unit)
        }
    }
}

private extension MiniPaywall {
    var isSeasonSkin: Bool {
        if case .seasonSkin = self { return true }
        return false
    }
}

/// The plant-limit card (Figma 583:4712 light, 583:6280 dark), shown before
/// song picking. Never a wall: "Got it" is the primary action, today's
/// seeds sit in the sky beside a dashed slot counting down to the next free
/// one, and Meadow+ is a quiet gold link that only exists once it is on sale.
struct PlantLimitSheet: View {
    var limit: PlantLimit
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        MiniSkySheet(wisp: CGRect(x: 80, y: 92, width: 250, height: 56)) { unit in
            seeds(unit: unit)
        } content: {
            MiniSkyTitle(text: limit.isDaily
                         ? SerifLine("You planted ", accent: "\(limit.usedToday) songs", tail: " today")
                         : SerifLine("You planted ", accent: "\(limit.usedThisWeek) songs", tail: " this week"))
            MiniSkyBody(text: message)
            allowance.padding(.top, 22)
            Button { dismiss() } label: {
                Text("Got it")
                    .font(.headline)
                    .foregroundStyle(Meadow.PlusSky.ink)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background(Meadow.PlusSky.neutralFill, in: Capsule())
                    .contentShape(Capsule())
            }
            .buttonStyle(.pressable)
            .padding(.top, 20)
            if model.sellsPlus {
                PlusQuietButton(title: "Plant freely with Meadow+", tint: Meadow.Pollen.ink) {
                    dismiss()
                    Task {
                        try? await Task.sleep(for: .seconds(0.4))
                        model.presentPaywall(.dropLimit)
                    }
                }
                .padding(.top, 6)
            }
        }
    }

    private var message: String {
        let wait = limit.nextFreeAt.map { "Your next free seed is ready in \(PlantLimit.countdown(to: $0))" }
            ?? "Your next free seed grows back soon"
        return "They’re out there now. \(wait), and you can still collect everything you find."
    }

    /// Today's seeds as markers, then the next one as a dashed slot.
    @ViewBuilder private func seeds(unit: CGFloat) -> some View {
        let shape = model.me?.markerShape ?? .circle
        let shown = Array(model.plantedSeeds.prefix(limit.isDaily ? min(3, limit.usedToday) : 3))
        let spots = [CGPoint(x: 96, y: 52), CGPoint(x: 150, y: 34), CGPoint(x: 204, y: 48)]
        ForEach(Array(shown.enumerated()), id: \.element.id) { index, seed in
            MiniSkyMarker(skin: model.me?.markerSkin ?? .matte, shape: shape, artwork: seed.track.artworkURL,
                          origin: spots[index], width: 44, unit: unit)
                .accessibilityHidden(true)
        }
        NextSeedSlot(nextFreeAt: limit.nextFreeAt)
            .frame(width: 56 * unit, height: 56 * unit)
            .position(x: 290 * unit, y: 74 * unit)
    }

    private var allowance: some View {
        HStack(alignment: .top, spacing: 16) {
            if let daily = limit.dailyLimit { meter("Today", used: limit.usedToday, of: daily) }
            meter("This week", used: limit.usedThisWeek, of: limit.weeklyLimit)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([limit.dailyLimit.map { "\(min(limit.usedToday, $0)) of \($0) today" },
                             "\(min(limit.usedThisWeek, limit.weeklyLimit)) of \(limit.weeklyLimit) this week"]
            .compactMap { $0 }.joined(separator: ", "))
    }

    private func meter(_ label: String, used: Int, of total: Int) -> some View {
        let share = total > 0 ? min(1, CGFloat(used) / CGFloat(total)) : 0
        return VStack(spacing: 8) {
            HStack {
                Text(label).foregroundStyle(Meadow.PlusSky.tertiary)
                Spacer(minLength: 4)
                Text("\(min(used, total)) of \(total)").fontWeight(.semibold).foregroundStyle(Meadow.PlusSky.ink)
            }
            .scaledFont(13, relativeTo: .footnote)
            Capsule().fill(Meadow.PlusSky.meterTrack)
                .frame(height: 4)
                .overlay(alignment: .leading) {
                    GeometryReader { geo in
                        Capsule().fill(Meadow.PlusSky.meterFill).frame(width: geo.size.width * share)
                    }
                }
        }
        .frame(maxWidth: .infinity)
    }
}

/// The dashed glass circle where the next free seed will grow, counting
/// down live (minute by minute) to the server's `next_free_at`.
private struct NextSeedSlot: View {
    var nextFreeAt: Date?

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            let short = nextFreeAt.map { PlantLimit.shortCountdown(to: $0, from: context.date) } ?? "Soon"
            Text(short)
                .scaledFont(12, weight: .semibold, relativeTo: .caption)
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
                .minimumScaleFactor(0.7)
                .lineLimit(1)
                .foregroundStyle(.white)
                .padding(4)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(.white.opacity(0.24), in: Circle())
                .background(.ultraThinMaterial.opacity(0.6), in: Circle())
                .overlay(Circle().strokeBorder(.white.opacity(0.8), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(nextFreeAt.map {
                    "Next free seed in \(PlantLimit.spokenCountdown(to: $0, from: context.date))"
                } ?? "Next free seed soon")
        }
    }
}

// MARK: - The sheet

/// A mini sheet (583:5118): the 176 pt sky strip with the sun and the
/// object, the content overlapping its fade, sized to fit at the medium
/// detent's place and growing to large at accessibility sizes.
private struct MiniSkySheet<Object: View, Content: View>: View {
    var wisp: CGRect?
    @ViewBuilder var object: (CGFloat) -> Object
    @ViewBuilder var content: () -> Content

    @State private var height: CGFloat = 460
    /// The home indicator's inset. The scroll view pads its content by it, so
    /// a detent of the content's height alone left the last links (Restore,
    /// Terms, Privacy) just under the fold.
    @State private var bottomInset: CGFloat = 0

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                MiniSkyStrip(wisp: wisp, object: object)
                VStack(spacing: 0) { content() }
                    .padding(.horizontal, 28)
                    .padding(.top, -26)
                    .padding(.bottom, 20)
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .ignoresSafeArea(edges: .top)
        .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.bottom } action: { bottomInset = $0 }
        .presentationDetents([.height(height + bottomInset), .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Meadow.PlusSky.sheet)
    }
}

/// The strip itself: the welcome's raster cropped to its cloud band, the
/// sun top right, one wisp, the fade into the sheet, then the object.
private struct MiniSkyStrip<Object: View>: View {
    var wisp: CGRect?
    @ViewBuilder var object: (CGFloat) -> Object

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let unit = width / 394
            ZStack(alignment: .topLeading) {
                SkyRaster.image(width: width).offset(y: -150 * unit)
                Circle().fill(Color(red: 1, green: 0.969, blue: 0.878).opacity(0.55))
                    .frame(width: 180 * unit, height: 180 * unit)
                    .blur(radius: 20 * unit)
                    .position(x: 380 * unit, y: -10 * unit)
                Circle().fill(Color(red: 1, green: 0.984, blue: 0.949))
                    .frame(width: 64 * unit, height: 64 * unit)
                    .blur(radius: 1.5)
                    .position(x: 380 * unit, y: 6 * unit)
                if let wisp {
                    SkyRaster.wisp(wisp.offsetBy(dx: 0, dy: 150), unit: unit, width: width)
                        .offset(y: -150 * unit)
                }
                LinearGradient(stops: [.init(color: Meadow.PlusSky.sheet.opacity(0), location: 0),
                                       .init(color: Meadow.PlusSky.sheet.opacity(0.85), location: 0.7),
                                       .init(color: Meadow.PlusSky.sheet, location: 1)],
                               startPoint: .top, endPoint: .bottom)
                    .frame(width: width, height: 80 * unit)
                    .offset(y: 96 * unit)
                ZStack(alignment: .topLeading) { object(unit) }
                    .frame(width: width, height: 176 * unit, alignment: .topLeading)
            }
            .frame(width: width, height: 176 * unit, alignment: .topLeading)
            .clipped()
        }
        .aspectRatio(394 / 176, contentMode: .fit)
        .accessibilityElement(children: .contain)
    }
}

/// The sheet title in the serif, one italic accent (the welcome's voice).
private struct MiniSkyTitle: View {
    var text: SerifLine

    var body: some View {
        PlusSkyText.serif(text)
            .scaledFont(28, design: .serif, relativeTo: .title)
            .tracking(-0.3)
            .multilineTextAlignment(.center)
            .foregroundStyle(Meadow.PlusSky.ink)
            .frame(maxWidth: .infinity)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }
}

private struct MiniSkyBody: View {
    var text: String

    var body: some View {
        Text(text)
            .scaledFont(16, relativeTo: .body)
            .lineSpacing(3)
            .multilineTextAlignment(.center)
            .foregroundStyle(Meadow.PlusSky.secondary)
            .padding(.horizontal, 4)
            .padding(.top, 10)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// One of your markers in the strip, by its top-left corner and width in
/// the 394-wide frame.
private struct MiniSkyMarker: View {
    var skin: MarkerSkin
    var shape: MarkerShape
    var artwork: URL?
    var isSelected = false
    var origin: CGPoint
    var width: CGFloat
    var unit: CGFloat

    var body: some View {
        let scale = width / 48
        MarkerView(skin: skin, shape: shape, state: MarkerState(), isSelected: isSelected) {
            ArtworkView(url: artwork, size: MarkerGeometry.artworkRect(shape).width, cornerRadius: 0)
        }
        .scaleEffect(scale * unit)
        .position(x: (origin.x + 24 * scale) * unit, y: (origin.y + 33 * scale) * unit)
        .accessibilityHidden(true)
    }
}

/// The dotted walk the background auto-plant sheet draws (583:5545).
private struct MiniWalk: View {
    var unit: CGFloat

    var body: some View {
        // The Figma path's own coordinates, moved to where the strip puts it.
        Path { path in
            func pt(_ across: CGFloat, _ down: CGFloat) -> CGPoint {
                CGPoint(x: (across - 11.5) * unit, y: (down + 30.5) * unit)
            }
            path.move(to: pt(1.5, 109.5))
            path.addCurve(to: pt(181.5, 69.5), control1: pt(81.5, 79.5), control2: pt(121.5, 97.5))
            path.addCurve(to: pt(341.5, 27.5), control1: pt(241.5, 41.5), control2: pt(281.5, 61.5))
            path.addCurve(to: pt(421.5, 1.5), control1: pt(371.5, 11.5), control2: pt(391.5, 7.5))
        }
        .stroke(.white.opacity(0.95), style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [0.5, 8]))
        .accessibilityHidden(true)
    }
}

/// You, walking: the blue location dot with its white ring.
private struct MiniLocationDot: View {
    var body: some View {
        Circle().fill(Color(red: 0.039, green: 0.522, blue: 1))
            .frame(width: 16, height: 16)
            .padding(1.5)
            .overlay(Circle().strokeBorder(.white, lineWidth: 3))
            .shadow(color: Color(red: 0, green: 0.2, blue: 0.5).opacity(0.3), radius: 4, y: 3)
            .accessibilityHidden(true)
    }
}

/// A gentle line of your year, walks per month, with this month marked
/// (583:5971). Decorative: it says what Meadow+ unlocks, not your numbers.
private struct MiniYearLine: View {
    var unit: CGFloat

    private static let points: [CGFloat] = [118, 110, 114, 98, 102, 84, 90, 72, 76, 56, 48]

    var body: some View {
        let line = path(closed: false)
        ZStack(alignment: .topLeading) {
            path(closed: true)
                .fill(LinearGradient(colors: [.white.opacity(0.45), .white.opacity(0)],
                                     startPoint: UnitPoint(x: 0.5, y: 48 / 176),
                                     endPoint: UnitPoint(x: 0.5, y: 150 / 176)))
            line.stroke(.white, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            Circle().fill(.white)
                .overlay(Circle().strokeBorder(Meadow.PlusSky.cta, lineWidth: 3))
                .frame(width: 18 * unit, height: 18 * unit)
                .position(x: 364 * unit, y: 48 * unit)
        }
        .frame(width: 394 * unit, height: 176 * unit)
        .accessibilityHidden(true)
    }

    /// Smooth steps between the months: each segment eases out flat, then in.
    private func path(closed: Bool) -> Path {
        Path { path in
            let heights = Self.points
            func pt(_ across: CGFloat, _ down: CGFloat) -> CGPoint { CGPoint(x: across * unit, y: down * unit) }
            path.move(to: pt(24, heights[0]))
            for index in 1..<heights.count {
                let start = 24 + CGFloat(index - 1) * 34, middle = start + 17
                path.addCurve(to: pt(start + 34, heights[index]),
                              control1: pt(middle, heights[index - 1]), control2: pt(middle, heights[index]))
            }
            if closed {
                path.addLine(to: pt(364, 150))
                path.addLine(to: pt(24, 150))
                path.closeSubpath()
            }
        }
    }
}
