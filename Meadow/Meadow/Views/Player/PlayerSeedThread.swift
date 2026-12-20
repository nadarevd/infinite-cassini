import SwiftUI

/// The page's scroll: the song (`header`), who planted the seed, then the
/// conversation, with the planter's note pinned at its head.
///
/// The song scrolls with the thread rather than sitting above it: fixed, the
/// hero and its counts filled a 667pt screen at large text and left no thread
/// to reach. Equatable on what it draws; the header is drawn from `seed` and
/// `planter`, which are compared, and the actions act on `seed` or on the
/// player's live state.
struct PlayerSeedThread<Header: View>: View, Equatable {
    var seed: Seed
    var header: Header
    /// Loaded alongside the comments; nil until then, and the row waits.
    var planter: UserProfile?
    var planterFailed = false
    /// The thread has loaded for this seed; until then the empty line stays away.
    var commentsLoaded = true
    var comments: [SeedComment]
    var openPlanter: () -> Void
    /// Someone was muted or blocked from a comment; drop what they wrote.
    var hideAuthor: (UUID) -> Void
    /// How far the thread is scrolled, 0 at rest and negative when pulled
    /// down past the top. Pulling down at the top returns to the card.
    var onScrollOffset: (CGFloat) -> Void
    /// Who is reading, so their own comments offer no Reply.
    var viewerID: UUID? = nil
    /// Starts a reply to a comment (MEAD-002).
    var reply: (SeedComment) -> Void = { _ in }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.seed == rhs.seed && lhs.planter == rhs.planter && lhs.planterFailed == rhs.planterFailed && lhs.commentsLoaded == rhs.commentsLoaded && lhs.comments == rhs.comments
    }

    @Environment(\.displayScale) private var displayScale

    private static var planted: Color { Color(red: 0x99 / 255, green: 0x99 / 255, blue: 0x99 / 255) }

    /// Room the floating composer takes over the end of the list: its 46pt,
    /// the 17pt under it, and a little air so the last comment clears it.
    private static var composerClearance: CGFloat { 46 + 17 + 10 }

    var body: some View {
        commentList
    }

    // MARK: - Planter

    /// Who planted it and where: the nameplate (or the plain row), then one
    /// place line. The plate carries the time, so the place line never does.
    private var planterSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            planterRow
            if let place = PlanterRow.place(of: seed) {
                Label {
                    Text(verbatim: place)
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "mappin")
                        .accessibilityHidden(true)
                }
                .labelStyle(PlaceLineStyle())
                .scaledFont(13)
                .foregroundStyle(.white.opacity(0.6))
                .padding(.leading, 4)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Planted at \(place)")
            }
        }
    }

    @ViewBuilder
    private var planterRow: some View {
        // A deleted planter keeps the row's shape so the thread does not
        // jump, but it is plain text: there is no profile left to open.
        if let gone = seed.deletedAuthor {
            planterIdentity(name: gone.label, handle: nil, badges: nil) { AvatarPlaceholder(size: 31) }
                .accessibilityElement(children: .combine)
        } else {
            let row = PlanterRow(seed: seed, planter: planter, failed: planterFailed)
            Button(action: openPlanter) {
                NameplateView(nameplateID: row.nameplateID, name: row.name,
                              subtitle: row.subtitle, avatar: AvatarView(profile: planter, size: 31),
                              size: .full) {
                    // Meadow's own seed says so beside the name, so the
                    // team's pick never reads as a stranger's.
                    let badges = UserBadges(isOfficial: planter?.isOfficial ?? seed.planterIsOfficial,
                                            isCurator: planter?.isCurator ?? seed.planterIsCurator,
                                            plus: planter?.plusBadge,
                                            size: 15, onDark: true, rank: planter?.questBadge)
                        .owned(by: planter?.id)
                    if !badges.isEmpty { badges }
                }
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(row.accessibilityLabel)
            .accessibilityHint("Opens their profile")
            // A skeleton while the profile loads, so no stand-in name flashes.
            .redacted(reason: row.isLoading ? .placeholder : [])
            .disabled(row.isLoading)
        }
    }

    private func planterIdentity<Avatar: View>(name: String, handle: String?, badges: UserBadges?,
                                               @ViewBuilder avatar: () -> Avatar) -> some View {
        HStack(spacing: 4) {
            avatar()
                .frame(width: 31, height: 31)
                .clipShape(Circle())
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 10) {
                    Text(verbatim: name)
                        .scaledFont(15)
                        .foregroundStyle(.white)
                        .layoutPriority(1)
                    // Meadow's own seed says so beside the name, so the
                    // team's pick never reads as a stranger's.
                    if let badges, !badges.isEmpty { badges }
                    if let handle {
                        Text(verbatim: handle)
                            .scaledFont(13)
                            .foregroundStyle(.white.opacity(0.5))
                    }
                }
                .tracking(0.2)
                .frame(minHeight: 18)
                Text("Planted \(seed.createdAt, format: .relative(presentation: .named))")
                    .scaledFont(13)
                    .foregroundStyle(Self.planted)
                    .frame(minHeight: 16)
            }
            .lineLimit(1)
            .padding(.leading, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - Comments

    private var note: String? {
        seed.message.flatMap { $0.isEmpty ? nil : $0 }
    }

    private var commentList: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                    .padding(.bottom, 16)
                VStack(alignment: .leading, spacing: 0) {
                    planterSection
                    Rectangle()
                        .fill(.white.opacity(0.14))
                        .frame(height: 1 / displayScale)
                        .padding(.top, 12)
                        .accessibilityHidden(true)
                    Text(comments.isEmpty ? "Comments" : "Comments (\(comments.count))")
                        .scaledFont(17, weight: .semibold)
                        .tracking(-0.43)
                        .foregroundStyle(.white)
                        .frame(minHeight: 22)
                        .padding(.top, 12)
                        .accessibilityAddTraits(.isHeader)

                    if note == nil && comments.isEmpty {
                        if commentsLoaded {
                        Text("No comments yet. Say something nice.")
                            .scaledFont(13)
                            .foregroundStyle(.white.opacity(0.5))
                            .padding(.top, 8)
                        }
                    } else {
                        VStack(spacing: 10) {
                            // The note leads the thread rather than sitting under
                            // the planter's name, but it is not a comment, so the
                            // count above leaves it out.
                            if let note {
                                PlayerPinnedNote(message: note, planter: planter)
                            }
                            ForEach(comments) { comment in
                                PlayerCommentRow(comment: comment,
                                                 onHidden: { hideAuthor(comment.authorID) },
                                                 onReply: comment.authorID == viewerID ? nil : { reply(comment) })
                                    .equatable()
                            }
                        }
                        .padding(.vertical, 10)
                    }
                }
                .padding(.horizontal, 20)
            }
        }
        // A short phone starts the thread low; the flash says there is more.
        .scrollIndicatorsFlash(onAppear: true)
        .contentMargins(.bottom, Self.composerClearance, for: .scrollContent)
        // Always bounces, so a short thread can still be pulled down to
        // return to the card.
        .scrollBounceBehavior(.always)
        .onScrollGeometryChange(for: CGFloat.self) { geometry in
            geometry.contentOffset.y + geometry.contentInsets.top
        } action: { _, offset in
            onScrollOffset(offset)
        }
        .scrollDismissesKeyboard(.interactively)
    }
}

/// The place line: a small pin and the name, hugging each other.
private struct PlaceLineStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            configuration.icon
            configuration.title
        }
    }
}

/// What the planter row shows: their nameplate, or the plain row while the
/// profile loads or when they wear none. A deleted planter never gets here.
struct PlanterRow: Equatable {
    var nameplateID: String?
    var name: String
    var subtitle: String
    var accessibilityLabel: String

    /// Shown when the profile could not be fetched, so the row is never a
    /// bare avatar and badges.
    static let fallbackName = "Planter"
    /// Placeholder text under the redaction while loading.
    static let loadingName = "Loading name"
    /// No profile yet and no failure: drawn as a skeleton.
    var isLoading: Bool

    init(seed: Seed, planter: UserProfile?, failed: Bool = false) {
        let profile = planter?.id == seed.planterID ? planter : nil
        isLoading = profile == nil && !failed
        nameplateID = profile?.nameplateID
        name = profile?.displayName ?? (failed ? Self.fallbackName : Self.loadingName)
        let when = seed.createdAt.formatted(.relative(presentation: .named, unitsStyle: .wide))
        subtitle = "Planted \(when)"
        let handle = profile.map { ", \($0.handleFormatted)" } ?? ""
        accessibilityLabel = isLoading ? "Loading planter" : "\(profile?.displayName ?? "Planter")\(handle), \(subtitle)"
    }

    /// The seed's place for the line under the plate: its neighbourhood or
    /// place name, never coordinates. Nil when there is no name to show.
    static func place(of seed: Seed) -> String? {
        guard let name = seed.placeName?.trimmingCharacters(in: .whitespacesAndNewlines),
              !name.isEmpty,
              name.wholeMatch(of: /[-+]?\d+(\.\d+)?°?\s*[NSns]?\s*,\s*[-+]?\d+(\.\d+)?°?\s*[EWew]?/) == nil
        else { return nil }
        return name
    }
}
