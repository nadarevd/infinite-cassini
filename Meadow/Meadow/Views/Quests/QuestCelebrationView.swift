import SwiftUI

/// Level up and badge tier up (Figma Celebration frames). Full screen,
/// following the system appearance.
struct QuestCelebrationView: View {
    var celebration: QuestCelebration
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var landed = false
    @State private var showsBadges = false
    @State private var trackSettled = false

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                if !reduceMotion { LeafBurst(fired: landed) }
                stage
            }
            .frame(minHeight: 220, maxHeight: 400)
            copy.fixedSize(horizontal: false, vertical: true)
            if let quest = model.quests.celebratedQuest {
                ClaimedQuestRow(quest: quest, landed: landed).padding(.top, 24)
            }
            Spacer(minLength: 16)
            footer
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 8)
        .background(alignment: .top) {
            LinearGradient(colors: [Meadow.Quest.hero, Meadow.Quest.hero.opacity(0)],
                           startPoint: .top, endPoint: .bottom)
                .frame(height: 600)
                .ignoresSafeArea()
        }
        .background(Meadow.Quest.sheet)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .sensoryFeedback(.success, trigger: landed)
        .sensoryFeedback(.impact(weight: .light), trigger: trackSettled)
        .task {
            try? await Task.sleep(for: .milliseconds(reduceMotion ? 50 : 500))
            landed = true
            try? await Task.sleep(for: .milliseconds(700))
            trackSettled = true
        }
        .sheet(isPresented: $showsBadges) { RankBoardView() }
    }

    @ViewBuilder private var stage: some View {
        switch celebration {
        case .levelUp(let level, _, _):
            LevelUpRing(level: level, landed: landed)
        case .tierUp(let tier, _):
            ZStack {
                if landed {
                    QuestRankBadge(tier: tier, size: 176).transition(.scale(scale: 0.6).combined(with: .opacity))
                } else {
                    QuestRankBadge(tier: tierBefore(tier), size: 176).transition(.opacity)
                }
            }
            .animation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(duration: 0.6), value: landed)
        case .nameplate(let id):
            NameplateView(nameplateID: id, name: model.me?.displayName ?? "",
                          subtitle: model.nameplates.definition(id)?.name,
                          avatar: AvatarView(profile: model.me, size: 31), size: .full)
                .padding(14)
                .background(Color(white: 0.11), in: .rect(cornerRadius: 20))
                .scaleEffect(landed || reduceMotion ? 1 : 0.85)
                .opacity(landed ? 1 : 0)
                .animation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(duration: 0.6), value: landed)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(plateName(id)) nameplate")
        }
    }

    private func plateName(_ id: String) -> String {
        model.nameplates.definition(id)?.name ?? id.capitalized
    }

    private func tierBefore(_ tier: RankTier) -> RankTier? {
        RankTier.forLevel(tier.minLevel - 1)
    }

    private var copy: some View {
        VStack(spacing: 6) {
            Text(headline).font(.largeTitle.bold())
            Text(detail).font(.subheadline).foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
        .padding(.top, 20)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private var headline: String {
        switch celebration {
        case .levelUp(let level, _, _): "You reached Level \(level)"
        case .tierUp(let tier, _): tier.title
        case .nameplate: "A new nameplate"
        }
    }

    private var detail: String {
        switch celebration {
        case .levelUp(let level, let xpToNext, _):
            level >= QuestLevels.cap ? "The top level" : "\(xpToNext) XP to Level \(level + 1)"
        case .tierUp(_, let level): "Level \(level). It now sits next to your name."
        case .nameplate(let id): "\(plateName(id)) is yours. Wear it under your name on seeds and your profile."
        }
    }

    @ViewBuilder private var footer: some View {
        switch celebration {
        case .levelUp(_, _, let skins):
            VStack(spacing: 0) {
                ForEach(skins, id: \.slot) { SkinRewardRow(reward: $0) }
                ForEach(model.quests.revealedNameplates, id: \.self) { NameplateRewardRow(nameplateID: $0) }
                MeadowButton(title: "Continue") { dismiss() }.padding(.top, 24)
            }
            // The claim just granted these on the server; read them back so
            // "Use" appears. A failed read only leaves "Use" hidden.
            .task { if !skins.isEmpty { try? await model.refreshOwnedMarkerSkins() } }
        case .tierUp(let tier, _):
            VStack(spacing: 14) {
                TierTrack(current: tier, lit: trackSettled || reduceMotion).padding(.bottom, 30)
                ForEach(model.quests.revealedNameplates, id: \.self) { NameplateRewardRow(nameplateID: $0) }
                MeadowButton(title: "Done") { dismiss() }
                Button("See all badges") { showsBadges = true }
                    .font(.headline)
                    .foregroundStyle(Meadow.link)
            }
        case .nameplate:
            VStack(spacing: 0) {
                ForEach(model.quests.revealedNameplates, id: \.self) { NameplateRewardRow(nameplateID: $0) }
                MeadowButton(title: "Continue") { dismiss() }.padding(.top, 24)
            }
        }
    }
}

/// The claim that crossed the level: its 96 pt mission art with the
/// Completed check (Figma `Quest/Mission Art`, Detail), landing with the ring.
private struct ClaimedQuestRow: View {
    var quest: Quest
    var landed: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 16) {
            Image(QuestMissionFamily(questID: quest.id).assetName(detail: true))
                .resizable()
                .frame(width: 96, height: 96)
                .overlay(alignment: .bottomTrailing) { check.offset(x: 2) }
                .scaleEffect(landed || reduceMotion ? 1 : 0.8)
                .opacity(landed ? 1 : 0)
                .animation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(duration: 0.5), value: landed)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text("Quest complete").font(.footnote).foregroundStyle(.secondary)
                Text(quest.title).font(.title3.weight(.semibold))
                Text("+\(quest.xp) XP").font(.footnote).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    /// The Completed variant's state mark: 30 pt, a 3 pt rim in the sheet's colour.
    private var check: some View {
        Image(systemName: "checkmark")
            .font(.system(size: 13, weight: .bold))
            .foregroundStyle(Meadow.onBrand)
            .frame(width: 30, height: 30)
            .background(Meadow.accent, in: Circle())
            .overlay(Circle().stroke(Meadow.Quest.sheet, lineWidth: 3))
    }
}

/// The 210 pt ring that fills its last part, then pops with the new level.
private struct LevelUpRing: View {
    var level: Int
    var landed: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Circle().inset(by: 6).stroke(Meadow.Quest.track, lineWidth: 12)
            Circle()
                .inset(by: 6)
                .trim(from: 0, to: landed ? 1 : 0.82)
                .stroke(Meadow.accent, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(reduceMotion ? nil : .easeOut(duration: 0.5), value: landed)
            Text("\(landed ? level : level - 1)")
                .font(.system(size: 88, weight: .heavy, design: .rounded))
                .tracking(-3.5)
                .contentTransition(reduceMotion ? .opacity : .numericText(value: Double(level)))
                .animation(.default, value: landed)
        }
        .frame(width: 210, height: 210)
        .scaleEffect(landed || reduceMotion ? 1 : 0.7)
        // The keyframed pop: ease-out-back, 0.7 to 1.
        .animation(reduceMotion ? nil : .timingCurve(0.45, 1.45, 0.8, 1, duration: 0.6), value: landed)
        .accessibilityLabel("Level \(level)")
    }
}

/// "Epic marker skin · Yours to keep", with the skin's own art. "Use"
/// equips it once you own it; a server without 030 names no skin, so the
/// row shows only the tier and offers nothing to use.
private struct SkinRewardRow: View {
    var reward: SkinReward
    @Environment(AppModel.self) private var model

    private var skin: MarkerSkin? { reward.skinID.map(MarkerSkin.init(rawValue:)) }

    var body: some View {
        HStack(spacing: 14) {
            MarkerView(skin: skin ?? .matte, shape: shape, state: MarkerState(), isSelected: false) {
                ArtworkView(url: model.me?.favoriteTrack?.artworkURL,
                            size: MarkerGeometry.artworkRect(shape).width, cornerRadius: 0)
            }
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold))
                Text(subtitle).font(.footnote).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            use
        }
        .padding(.vertical, 8)
    }

    private var shape: MarkerShape { model.me?.markerShape ?? .circle }

    /// A Meadow+ skin on a level slot only counts as owned while you are a
    /// member (server 043), so it is not promised as yours to keep.
    private var subtitle: String {
        if let skin, MarkerSkinCatalog.plusSkins.contains(skin), !model.ownedMarkerSkins.contains(skin) {
            return "Part of Meadow+"
        }
        return "Yours to keep"
    }

    private var title: String {
        let tier = "\(reward.tier.rawValue.capitalized) marker skin"
        return skin.map { "\($0.definition.name) · \(tier)" } ?? tier
    }

    @ViewBuilder private var use: some View {
        if let skin, model.ownedMarkerSkins.contains(skin) {
            if model.me?.markerSkin == skin {
                Label("In use", systemImage: "checkmark")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Meadow.accent)
            } else {
                Button("Use") { Task { await model.equipMarkerSkin(skin, shape: shape) } }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .tint(Meadow.accent)
                    .accessibilityLabel("Use \(skin.definition.name)")
            }
        }
    }
}

/// "Ember · Nameplate", with Equip, or In use once it is on.
private struct NameplateRewardRow: View {
    var nameplateID: String
    @Environment(AppModel.self) private var model

    private var name: String { model.nameplates.definition(nameplateID)?.name ?? nameplateID.capitalized }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 14) { words; equip }
            VStack(alignment: .leading, spacing: 8) { words; equip }
        }
        .padding(.vertical, 8)
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(name) · Nameplate").font(.subheadline.weight(.semibold))
            Text("Earned through Quests").font(.footnote).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var equip: some View {
        if model.me?.nameplateID == nameplateID {
            Label("In use", systemImage: "checkmark")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Meadow.accent)
        } else {
            Button("Equip") { Task { await model.equipNameplate(nameplateID) } }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .tint(Meadow.accent)
                .accessibilityLabel("Equip \(name)")
        }
    }
}

/// The seven tiers in a row, the new one larger and lit.
private struct TierTrack: View {
    var current: RankTier
    var lit: Bool

    var body: some View {
        HStack(alignment: .bottom, spacing: 12) {
            ForEach(RankTier.allCases, id: \.self) { tier in
                let isCurrent = tier == current && lit
                VStack(spacing: 6) {
                    QuestRankBadge(tier: tier, size: isCurrent ? 44 : 34)
                        .opacity(tier.minLevel > current.minLevel ? 0.45 : 1)
                    Text("\(tier.minLevel)")
                        .font(.system(.caption2, design: .rounded).weight(isCurrent ? .bold : .medium))
                        .foregroundStyle(isCurrent ? .primary : .secondary)
                }
            }
        }
        .animation(.spring(duration: 0.5), value: lit)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Badge \(current.title), \((RankTier.allCases.firstIndex(of: current) ?? 0) + 1) of 7")
    }
}

/// Every badge tier and the level that earns it ("See all badges").
struct RankBoardView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(RankTier.allCases, id: \.self) { tier in
                HStack(spacing: 14) {
                    QuestRankBadge(tier: tier, size: 40)
                    Text(tier.title).font(.headline)
                    Spacer()
                    Text("Level \(tier.minLevel)").foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
            }
            .navigationTitle("Badges")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

/// 22 leaves burst from the ring and settle where the Figma frame has them,
/// in 1.6 s, then stop. One Canvas, redrawn only while it moves.
private struct LeafBurst: View {
    var fired: Bool
    @State private var start: Date?

    var body: some View {
        TimelineView(.animation(paused: !isMoving)) { context in
            Canvas { canvas, size in
                let progress = start.map { min(1, context.date.timeIntervalSince($0) / 1.6) } ?? 0
                guard progress > 0 else { return }
                for (index, leaf) in Leaf.all.enumerated() {
                    draw(leaf, index: index, progress: progress, in: &canvas, size: size)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: fired) { _, fired in if fired { start = .now } }
    }

    private var isMoving: Bool {
        guard let start else { return false }
        return Date.now.timeIntervalSince(start) < 1.7
    }

    private func draw(_ leaf: Leaf, index: Int, progress: Double, in canvas: inout GraphicsContext, size: CGSize) {
        let eased = 1 - pow(1 - progress, 3)
        let origin = CGPoint(x: size.width / 2, y: size.height / 2)
        // Figma's stage is 402 wide with the ring at its centre.
        let target = CGPoint(x: origin.x + (leaf.centreX - 201), y: origin.y + (leaf.centreY - 210))
        let drift = sin(progress * .pi * 2 + Double(index)) * 4
        let point = CGPoint(x: origin.x + (target.x - origin.x) * eased + drift,
                            y: origin.y + (target.y - origin.y) * eased + 12 * progress * progress)
        var copy = canvas
        copy.translateBy(x: point.x, y: point.y)
        copy.rotate(by: .degrees(leaf.rotation * eased))
        copy.opacity = leaf.opacity * min(1, progress * 4)
        copy.fill(Leaf.path(size: leaf.size), with: .color(Leaf.colors[index % Leaf.colors.count]))
    }
}

private struct Leaf {
    var centreX: Double, centreY: Double, rotation: Double, size: Double, opacity: Double

    static let colors: [Color] = [Color(red: 0.247, green: 0.851, blue: 0.408),
                                  Color(red: 0.431, green: 0.910, blue: 0.569),
                                  Color(red: 0.659, green: 0.969, blue: 0.745),
                                  Color(red: 0.898, green: 0.714, blue: 0.290)]

    /// The lens leaf from the frame, centred on the origin.
    static func path(size: Double) -> Path {
        Path { path in
            let near = size / 6, far = size * 5 / 6
            path.move(to: CGPoint(x: near, y: far))
            path.addCurve(to: CGPoint(x: far, y: near), control1: CGPoint(x: near, y: size * 0.4375),
                          control2: CGPoint(x: size * 0.3958, y: near))
            path.addCurve(to: CGPoint(x: near, y: far), control1: CGPoint(x: far, y: size * 0.6042),
                          control2: CGPoint(x: size * 0.5625, y: far))
        }
        .offsetBy(dx: -size / 2, dy: -size / 2)
    }

    /// Centres, rotations and sizes from the Level up frame (365:11869).
    static let all: [Leaf] = [
        .init(centreX: 15.4, centreY: 211.5, rotation: -87.8, size: 9.4, opacity: 0.75),
        .init(centreX: 53.6, centreY: 193.0, rotation: 147.8, size: 18.5, opacity: 0.73),
        .init(centreX: 157.8, centreY: 404.4, rotation: -27.6, size: 15.9, opacity: 0.77),
        .init(centreX: 208.4, centreY: 392.1, rotation: 158.3, size: 9.9, opacity: 0.77),
        .init(centreX: 253.5, centreY: 315.4, rotation: 10.8, size: 19.3, opacity: 0.60),
        .init(centreX: -27.7, centreY: 275.0, rotation: -150.9, size: 10.3, opacity: 0.80),
        .init(centreX: 129.4, centreY: 83.7, rotation: 5.2, size: 10.0, opacity: 0.75),
        .init(centreX: 223.5, centreY: 377.1, rotation: -55.3, size: 12.0, opacity: 0.90),
        .init(centreX: 103.3, centreY: 333.5, rotation: 26.6, size: 9.0, opacity: 0.66),
        .init(centreX: 318.5, centreY: 92.8, rotation: 142.9, size: 10.8, opacity: 0.73),
        .init(centreX: 212.8, centreY: 13.2, rotation: -80.6, size: 9.6, opacity: 0.75),
        .init(centreX: 288.4, centreY: 268.8, rotation: 114.9, size: 12.9, opacity: 0.84),
        .init(centreX: 338.2, centreY: 155.2, rotation: -178.5, size: 13.3, opacity: 0.75),
        .init(centreX: 291.3, centreY: 56.8, rotation: -95.1, size: 13.3, opacity: 0.66),
        .init(centreX: 184.6, centreY: 84.9, rotation: 84.0, size: 11.2, opacity: 0.94),
        .init(centreX: 410.2, centreY: 166.2, rotation: 90.9, size: 18.3, opacity: 0.84),
        .init(centreX: 84.3, centreY: 157.8, rotation: -128.7, size: 11.9, opacity: 0.65),
        .init(centreX: 41.6, centreY: 311.6, rotation: -96.0, size: 16.8, opacity: 0.98),
        .init(centreX: 349.9, centreY: 199.5, rotation: -158.8, size: 15.0, opacity: 0.59),
        .init(centreX: 351.8, centreY: 188.0, rotation: 148.5, size: 18.5, opacity: 0.76),
        .init(centreX: 352.4, centreY: 335.6, rotation: -95.2, size: 18.8, opacity: 0.56),
        .init(centreX: 297.1, centreY: 365.1, rotation: 122.3, size: 16.4, opacity: 0.94)
    ]
}
