import SwiftUI

/// The contextual Meadow+ sheets (Figma 553:1533 season skin, 553:1816
/// background auto-plant, 553:1926 stats; light frames 553:2039–2440). One
/// shape: an illustration of the thing you reached for, why it is Meadow+,
/// the yearly trial, its terms, and a quiet way out.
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
        ScrollView {
            VStack(spacing: 14) {
                illustration
                VStack(alignment: .leading, spacing: 6) {
                    if case .seasonSkin = kind {
                        HStack(spacing: 8) {
                            PlusBadge(kind: .plus, size: 16)
                            Text("Season skin · \(Self.season())")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Meadow.Pollen.ink)
                        }
                    }
                    Text(title)
                        .font(.title2.bold())
                        .foregroundStyle(Meadow.ink)
                        .accessibilityAddTraits(.isHeader)
                    Text(message)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)

                PlusPrimaryButton(title: offer?.button ?? "See Meadow+", isBusy: purchase.isBusy) {
                    Task { if await purchase.buy(.yearly, model: model) { dismiss() } }
                }
                .disabled(store.offer(for: .yearly) == nil)
                if let offer {
                    Text(offer.shortDisclosure)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                PlusQuietButton(title: quietTitle) { quietAction() }
                PlusLegalLinks(purchase: purchase)
            }
            .padding(.horizontal, 24)
            .padding(.top, 24)
            .padding(.bottom, 12)
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Meadow.Quest.sheet)
        .task { await store.load() }
        .onChange(of: model.isPremium) { _, member in if member { dismiss() } }
        .plusPurchaseAlert(purchase)
    }

    // MARK: - Copy

    private var title: String {
        switch kind {
        case .seasonSkin(let skin): return "Wear \(MarkerSkinCatalog.bundled.definition(for: skin).name) this \(Self.season().lowercased())"
        case .backgroundAutoPlant: return "Plant while you walk, even with Meadow closed"
        case .stats: return "Your whole year, kept"
        }
    }

    private var message: String {
        switch kind {
        case .seasonSkin:
            return "Season skins come with Meadow+ and change with the seasons. Skins you earned or bought stay yours either way."
        case .backgroundAutoPlant:
            return "With Meadow+, the song you’re playing is planted as you move, up to \(AutoPlantRule.backgroundDailyCap) a day. A Live Activity shows each one. Foreground auto-plant stays in your free 3 a week."
        case .stats:
            return "Meadow saves every walk, plant and collect from day one, free. Meadow+ lets you look back by month, year and all time."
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

    // MARK: - Illustrations

    @ViewBuilder private var illustration: some View {
        switch kind {
        case .seasonSkin(let skin):
            MiniMap(height: 170) {
                MarkerView(skin: skin, shape: model.me?.markerShape ?? .circle, state: MarkerState(), isSelected: true) {
                    ArtworkView(url: model.me?.favoriteTrack?.artworkURL,
                                size: MarkerGeometry.artworkRect(model.me?.markerShape ?? .circle).width,
                                cornerRadius: 0)
                }
                .scaleEffect(1.25)
                .offset(y: -12)
            }
        case .backgroundAutoPlant:
            MiniMap(height: 160, trail: true) { EmptyView() }
        case .stats:
            StatsPreview()
        }
    }
}

/// The little map behind a mini paywall: land, a park, two roads, and an
/// optional walk trail with three seeds and you at its end.
private struct MiniMap<Content: View>: View {
    var height: CGFloat
    var trail = false
    @ViewBuilder var content: () -> Content
    @Environment(AppModel.self) private var model

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack {
                Meadow.Pollen.mapLand
                Ellipse().fill(Meadow.Pollen.mapPark)
                    .frame(width: w * 0.34, height: h * 0.41)
                    .position(x: w * 0.82, y: h * 0.26)
                Path { p in
                    p.move(to: CGPoint(x: w * 0.34, y: 0)); p.addLine(to: CGPoint(x: w * 0.42, y: h))
                    p.move(to: CGPoint(x: 0, y: h * 0.78))
                    p.addCurve(to: CGPoint(x: w, y: h * 0.52),
                               control1: CGPoint(x: w * 0.35, y: h * 0.65), control2: CGPoint(x: w * 0.6, y: h * 0.62))
                }
                .stroke(Meadow.Pollen.mapRoad, lineWidth: 14)
                if trail { walk(w: w, h: h) }
                content().position(x: w / 2, y: h / 2)
            }
        }
        .frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .accessibilityHidden(true)
    }

    @ViewBuilder private func walk(w: CGFloat, h: CGFloat) -> some View {
        Path { p in
            p.move(to: CGPoint(x: w * 0.07, y: h * 0.82))
            p.addCurve(to: CGPoint(x: w * 0.6, y: h * 0.6),
                       control1: CGPoint(x: w * 0.3, y: h * 0.7), control2: CGPoint(x: w * 0.4, y: h * 0.2))
            p.addCurve(to: CGPoint(x: w * 0.94, y: h * 0.21),
                       control1: CGPoint(x: w * 0.8, y: h * 0.95), control2: CGPoint(x: w * 0.9, y: h * 0.5))
        }
        .stroke(Meadow.accent, style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [2, 7]))
        let covers = Array((model.plantedSeeds + model.collectedSeeds).map(\.track.artworkURL).prefix(3))
        ForEach(0..<3, id: \.self) { index in
            let spot = [CGPoint(x: 0.2, y: 0.52), CGPoint(x: 0.5, y: 0.22), CGPoint(x: 0.74, y: 0.38)][index]
            MarkerView(skin: model.me?.markerSkin ?? .matte, shape: model.me?.markerShape ?? .circle,
                       state: MarkerState(), isSelected: false) {
                ArtworkView(url: covers.indices.contains(index) ? covers[index] : nil,
                            size: MarkerGeometry.artworkRect(model.me?.markerShape ?? .circle).width, cornerRadius: 0)
            }
            .scaleEffect(0.55)
            .position(x: w * spot.x, y: h * spot.y)
        }
        Circle().fill(Color.blue)
            .overlay(Circle().strokeBorder(.white, lineWidth: 3))
            .frame(width: 16, height: 16)
            .position(x: w * 0.94, y: h * 0.21)
    }
}

/// The stats sheet's month chart: your real weeks filled, the rest of the
/// year drawn as dashed outlines, the current week in full green.
private struct StatsPreview: View {
    @State private var range = 1
    private static let heights: [CGFloat] = [34, 52, 40, 66, 58, 65, 52, 69, 56, 43, 60, 47]

    var body: some View {
        VStack(spacing: 14) {
            Picker("Range", selection: $range) {
                Text("Week").tag(0); Text("Month").tag(1); Text("Year").tag(2); Text("All time").tag(3)
            }
            .pickerStyle(.segmented)
            .disabled(true)
            HStack(alignment: .bottom, spacing: 7.5) {
                ForEach(Self.heights.indices, id: \.self) { index in
                    let shape = UnevenRoundedRectangle(topLeadingRadius: 5, topTrailingRadius: 5)
                    Group {
                        if index < 4 {
                            shape.fill(Meadow.accent.opacity(0.18))
                        } else if index == 4 {
                            shape.fill(Meadow.accent)
                        } else {
                            shape.strokeBorder(Color(.separator), style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
                        }
                    }
                    .frame(height: Self.heights[index])
                }
            }
            .frame(height: 100, alignment: .bottom)
        }
        .accessibilityHidden(true)
    }
}

/// The plant-limit card (Figma 553:1646 dark, 553:2156 light), shown before
/// song picking. Never a wall: "Got it" is the primary action, the countdown
/// says when the next free seed grows back, and Meadow+ is a quiet gold link
/// that only exists once it is on sale.
struct PlantLimitSheet: View {
    var limit: PlantLimit
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                seeds
                VStack(alignment: .leading, spacing: 6) {
                    Text(limit.isDaily ? "You planted \(limit.usedToday) songs today" : "You planted \(limit.usedThisWeek) songs this week")
                        .font(.title2.bold())
                        .foregroundStyle(Meadow.ink)
                        .accessibilityAddTraits(.isHeader)
                    Text(message)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                allowance
                Button { dismiss() } label: {
                    Text("Got it")
                        .font(.headline)
                        .foregroundStyle(Meadow.ink)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(Color(.tertiarySystemFill), in: Capsule())
                }
                .buttonStyle(.pressable)
                if model.sellsPlus {
                    PlusQuietButton(title: "Plant freely with Meadow+", tint: Meadow.Pollen.ink) {
                        dismiss()
                        Task {
                            try? await Task.sleep(for: .seconds(0.4))
                            model.presentPaywall(.dropLimit)
                        }
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 24)
            .padding(.bottom, 12)
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Meadow.Quest.sheet)
    }

    private var message: String {
        let wait = limit.nextFreeAt.map { "Your next free seed is ready in \(PlantLimit.countdown(to: $0))" }
            ?? "Your next free seed grows back soon"
        return "They’re out there now. \(wait), and you can still collect everything you find."
    }

    /// Your last three seeds, as markers.
    private var seeds: some View {
        HStack(alignment: .bottom, spacing: 14) {
            ForEach(Array(model.plantedSeeds.prefix(3))) { seed in
                MarkerView(skin: model.me?.markerSkin ?? .matte, shape: model.me?.markerShape ?? .circle,
                           state: MarkerState(), isSelected: false) {
                    ArtworkView(url: seed.track.artworkURL,
                                size: MarkerGeometry.artworkRect(model.me?.markerShape ?? .circle).width, cornerRadius: 0)
                }
                .scaleEffect(0.8)
                .frame(width: 38.4, height: 52.8)
            }
        }
        .padding(.top, 8)
        .accessibilityHidden(true)
    }

    private var allowance: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let daily = limit.dailyLimit { dots("Today", used: limit.usedToday, of: daily) }
            dots("This week", used: limit.usedThisWeek, of: limit.weeklyLimit)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([limit.dailyLimit.map { "\(min(limit.usedToday, $0)) of \($0) today" },
                             "\(min(limit.usedThisWeek, limit.weeklyLimit)) of \(limit.weeklyLimit) this week"]
            .compactMap { $0 }.joined(separator: ", "))
    }

    private func dots(_ label: String, used: Int, of total: Int) -> some View {
        HStack(spacing: 10) {
            Text(label).font(.footnote).foregroundStyle(.secondary).frame(width: 72, alignment: .leading)
            HStack(spacing: 4) {
                ForEach(0..<total, id: \.self) { index in
                    Circle()
                        .fill(index < used ? Meadow.accent : Color(.tertiaryLabel))
                        .frame(width: 10, height: 10)
                }
            }
            Text("\(min(used, total)) of \(total)").font(.footnote).foregroundStyle(Meadow.ink)
        }
    }
}
