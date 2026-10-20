import SwiftUI

/// Choose the nameplate under your name on the seeds you plant. A live
/// preview on top, then Weather, Nature, Cities and Fantasy. Equips on tap,
/// at once; a refusal puts the old one back with a toast (`equipNameplate`).
struct NameplatePicker: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var lockedTaps = 0

    private var store: NameplateStore { model.nameplates }
    private var equipped: String? { model.me?.nameplateID }

    /// One column from AX1 up, so names and hints never truncate.
    private var columns: [GridItem] {
        let column = GridItem(.flexible(), spacing: 12, alignment: .top)
        return Array(repeating: column, count: typeSize.isAccessibilitySize ? 1 : 2)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                preview
                noneTile
                ForEach(NameplatePickerLogic.sections(store.catalog)) { section in
                    VStack(alignment: .leading, spacing: 10) {
                        Text(NameplatePickerLogic.title(section.group))
                            .font(.headline)
                            .accessibilityAddTraits(.isHeader)
                        if section.group == .fantasy {
                            Text("Earned through quests.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        LazyVGrid(columns: columns, spacing: 12) {
                            ForEach(section.items) { tile($0) }
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Nameplate")
        .navigationBarTitleDisplayMode(.inline)
        .sensoryFeedback(.selection, trigger: equipped)
        .sensoryFeedback(.impact(weight: .light), trigger: lockedTaps)
        .task { await store.load() }
    }

    /// You, wearing what is equipped, on the player's dark ground.
    private var preview: some View {
        NameplateView(nameplateID: equipped, name: model.me?.displayName ?? "",
                      subtitle: "Planted just now",
                      avatar: AvatarView(profile: model.me, size: 31), size: .full) { myBadges }
            .padding(14)
            .background(Color(white: 0.11), in: .rect(cornerRadius: 20))
            .padding(.top, 8)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Preview, \(store.definition(equipped)?.name ?? "no nameplate")")
            .animation(.easeInOut(duration: 0.2), value: equipped)
    }

    /// Your badges, as they show beside your name on the planter row.
    @ViewBuilder
    private var myBadges: some View {
        let me = model.me
        let badges = UserBadges(isOfficial: me?.isOfficial ?? false, isCurator: me?.isCurator ?? false,
                                plus: me?.plusBadge, size: 15, onDark: true, rank: me?.questBadge)
            .owned(by: me?.id)
        if !badges.isEmpty { badges }
    }

    private var noneTile: some View {
        Button {
            Task { await model.equipNameplate(nil) }
        } label: {
            HStack {
                Image(systemName: "circle.slash").accessibilityHidden(true)
                Text("None").font(.subheadline.weight(.semibold))
                Spacer(minLength: 0)
                if equipped == nil {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Meadow.accent)
                        .accessibilityHidden(true)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity)
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 16))
            .overlay {
                if equipped == nil {
                    RoundedRectangle(cornerRadius: 16).strokeBorder(Meadow.accent, lineWidth: 2.5)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("No nameplate")
        .accessibilityAddTraits(equipped == nil ? .isSelected : [])
    }

    private func tile(_ item: NameplateDefinition) -> some View {
        let state = NameplatePickerLogic.state(item, owned: store.owned, equipped: equipped)
        return Button {
            if state == .locked {
                lockedTaps += 1
            } else {
                Task { await model.equipNameplate(item.id) }
            }
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                NameplateView(nameplateID: item.id, name: model.me?.displayName ?? item.name, subtitle: nil,
                              avatar: AvatarView(profile: model.me, size: 31), size: .compact) { myBadges }
                    .frame(maxWidth: .infinity)
                    .saturation(state == .locked ? 0.2 : 1)
                    .opacity(state == .locked ? 0.6 : 1)
                    .overlay {
                        if state == .equipped {
                            RoundedRectangle(cornerRadius: 12).strokeBorder(Meadow.accent, lineWidth: 3)
                        }
                    }
                    .accessibilityHidden(true)
                Text(item.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(state == .locked ? Meadow.inkSecondary : Meadow.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if state == .locked, let hint = item.earnHint {
                    Label(hint, systemImage: "lock.fill")
                        .font(.footnote)
                        .foregroundStyle(Meadow.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else if state == .equipped {
                    Label("In use", systemImage: "checkmark")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Meadow.accent)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel(item, state: state))
        .accessibilityAddTraits(state == .equipped ? .isSelected : [])
        .accessibilityHint(state == .owned ? "Puts it on" : "")
    }

    private func accessibilityLabel(_ item: NameplateDefinition, state: NameplatePickerLogic.TileState) -> String {
        switch state {
        case .locked: "\(item.name), locked, \(item.earnHint ?? "earned through quests")"
        case .equipped: "\(item.name), in use"
        case .owned: item.name
        }
    }
}
