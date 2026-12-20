import MapKit
import SwiftUI

/// A day of somebody's plantings as one row (`PlantedDay`): who, how many,
/// when, and the songs as a carousel of covers.
///
/// Laid out like `ActivityRow` (avatar, name line, the leaf verb) so it reads
/// as the same kind of thing, but with no like, comment or repost bar: those
/// belong to each seed, on the day's page. A cover opens its seed the way
/// tapping a planting's pill does; anywhere else opens the day.
struct PlantedDayRow: View {
    var day: PlantedDay
    var onOpenSeed: (Activity) -> Void
    var onOpenDay: () -> Void
    var onOpenProfile: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Button(action: onOpenProfile) { PlantedDayAvatar(actor: day.newest.actor) }
                .buttonStyle(.plain)
                .accessibilityLabel("\(day.newest.actor.displayName)'s profile")

            VStack(alignment: .leading, spacing: 2) {
                VStack(alignment: .leading, spacing: 2) {
                    UserNameLine(actor: day.newest.actor, date: day.newest.createdAt)
                    Label(day.summary, systemImage: "leaf.fill")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                    if let totals = day.totals {
                        Text(totals)
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                }
                // One element with the count; the covers are their own buttons.
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isButton)
                .accessibilityHint("Opens the day's seeds")
                .accessibilityAction(named: "Open profile", onOpenProfile)

                carousel.padding(.top, 8)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .contentShape(.rect)
        .onTapGesture(perform: onOpenDay)
    }

    /// Runs to the screen's edge rather than stopping at the text column, so
    /// it is obvious there is more to swipe to.
    private var carousel: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: 12) {
                ForEach(day.plantings) { planting in
                    if let seed = planting.seed {
                        PlantedDayCover(seed: seed) { onOpenSeed(planting) }
                    }
                }
            }
            .scrollTargetLayout()
            .padding(.trailing, 16)
        }
        .scrollTargetBehavior(.viewAligned)
        .padding(.trailing, -16)
    }
}

/// One cover in the carousel: square art, title, artist. A seed the viewer
/// may not see yet is the mystery face, as on the map, and says nothing more.
struct PlantedDayCover: View {
    var seed: Seed
    var action: () -> Void

    static let size: CGFloat = 104

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                Group {
                    if seed.isTrackWithheld {
                        MysteryFace()
                    } else {
                        ArtworkView(url: seed.track.artworkURL, size: Self.size, cornerRadius: 0)
                    }
                }
                .frame(width: Self.size, height: Self.size)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                VStack(alignment: .leading, spacing: 1) {
                    Text(seed.isTrackWithheld ? "A mystery seed" : seed.track.title)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.primary)
                    if !seed.isTrackWithheld {
                        Text(seed.track.artistName)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .lineLimit(1)
                .frame(width: Self.size, alignment: .leading)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(seed.isTrackWithheld ? "A mystery seed"
                                : "\(seed.track.title) by \(seed.track.artistName)")
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Opens the seed")
    }
}

/// The 40 pt avatar `ActivityRow` draws, for a row that is not one.
struct PlantedDayAvatar: View {
    var actor: ActivityActor
    static let size: CGFloat = 40

    var body: some View {
        ZStack {
            if let url = ProfileMediaFiles.resolve(actor.avatarURL) {
                ArtworkView(url: url, size: Self.size, cornerRadius: Self.size / 2)
            } else {
                AvatarPlaceholder(size: Self.size)
            }
        }
        .frame(width: Self.size, height: Self.size)
        .clipShape(Circle())
    }
}

/// "Planted on Dec 19": the day's seeds on a small map, then each as its
/// usual row with its own likes, replies and reposts.
///
/// Reads the lane's store rather than a copy, so a like here is the same like
/// as on the profile and the counts stay in step. The map shows only where
/// the rows already say each seed is (exact for yours, the server's rounded
/// point for anyone else's) and fetches nothing.
struct PlantedDayView: View {
    var store: ProfileActivityStore
    var dayID: PlantedDay.ID
    var ownerID: UUID
    var onOpenProfile: (UUID) -> Void

    @Environment(AppModel.self) private var model
    @State private var selected: UUID?
    @State private var openPost: Activity?
    /// Kept once found, so the page survives the day dropping out of the
    /// lane (a refresh, a hidden seed) instead of going blank under you.
    @State private var lastDay: PlantedDay?

    private var day: PlantedDay? {
        let entries = PlantedDayGrouping.entries(store.items, ownerID: ownerID)
        for case .plantedDay(let day) in entries where day.id == dayID { return day }
        return nil
    }

    var body: some View {
        let shown = day ?? lastDay
        Group {
            if let shown {
                content(shown)
            } else {
                ContentUnavailableView("Nothing here any more", systemImage: "leaf")
            }
        }
        .navigationTitle(shown.map { "Planted on \($0.day.formatted(.dateTime.month(.abbreviated).day()))" } ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $openPost) { PostDetailView(activity: $0) }
        .onChange(of: day, initial: true) { _, day in if let day { lastDay = day } }
    }

    private func content(_ day: PlantedDay) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    map(day) { id in
                        withAnimation(.snappy) { selected = id }
                        withAnimation(.snappy) { proxy.scrollTo(id, anchor: .center) }
                    }
                    .frame(height: 220)
                    .padding(.bottom, 8)

                    LazyVStack(spacing: 0) {
                        ForEach(day.plantings) { planting in
                            ActivityRow(
                                activity: planting,
                                onLike: { store.toggleLike(planting) },
                                onRepost: { store.toggleRepost(planting) },
                                onOpen: { openPost = planting.openTarget },
                                onOpenProfile: { onOpenProfile(planting.actor.id) },
                                onHidden: { store.hide(planting) })
                            .background(selected == planting.seed?.id ? Meadow.accent.opacity(0.12) : .clear)
                            .id(planting.seed?.id)
                            Divider()
                        }
                    }
                }
            }
        }
    }

    /// Still, so the page scrolls rather than the map: the camera frames
    /// every marker and a tap on one finds its row.
    private func map(_ day: PlantedDay, select: @escaping (UUID) -> Void) -> some View {
        Map(initialPosition: .automatic, interactionModes: []) {
            ForEach(day.seeds) { seed in
                Annotation("", coordinate: seed.coordinate, anchor: MarkerGeometry.mapAnchorUnit) {
                    SeedMarkerView(seed: seed, visibility: model.visibility(of: seed),
                                   isSelected: selected == seed.id, viewer: model.me?.id)
                        .padding(MarkerGeometry.mapOverhang)
                        .onTapGesture { select(seed.id) }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(seed.isTrackWithheld ? "A mystery seed"
                                                : "\(seed.track.title) by \(seed.track.artistName)")
                        .accessibilityAddTraits(.isButton)
                }
                .annotationTitles(.hidden)
            }
        }
        .mapStyle(.standard(pointsOfInterest: .excludingAll))
    }
}
