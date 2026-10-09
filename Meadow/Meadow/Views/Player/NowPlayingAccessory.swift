import SwiftUI

/// The pill, in the tab bar's own accessory slot.
///
/// The system owns its glass, its size and where it sits: above the tab bar
/// while the bar is expanded, and inline between the selected tab and the
/// "New post" button once the bar minimizes on scroll. This view draws what
/// goes inside and tells the player where it is, so the card can grow out of
/// it. A drag up starts that growth; the overlay follows the same drag.
///
/// It presents nothing itself. The accessory re-lays out the moment a sheet
/// appears over it and took a sheet it presented down with it (see f8f2715),
/// so planting is handed to the player, which presents from outside.
struct NowPlayingAccessory: View {
    @Environment(AppModel.self) private var model
    @Environment(\.tabViewBottomAccessoryPlacement) private var placement
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isInline: Bool { placement == .inline }
    private var player: SeedPlayer { model.seedPlayer }

    var body: some View {
        NowPlayingPill(isInline: isInline)
            .background { NowPlayingPillWash(palette: player.palette) }
            // Above the bar the card covers the slot while it is open, and the
            // pill under it showed through the glass. Inline the card sits
            // above the bar instead, and an emptied slot read as broken.
            .opacity(player.detent > .pill && !isInline ? 0 : 1)
            .contentShape(.rect)
            .onTapGesture { open() }
            .gesture(drag)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
                player.accessory = .init(frame: frame, isInline: isInline)
            }
            .onChange(of: isInline) { _, inline in player.accessory?.isInline = inline }
            .accessibilityIdentifier("now-playing-pill")
            .accessibilityAction(named: "Open") { open() }
            .accessibilityAction(named: "Close") { close() }
    }

    private var spring: Animation? { reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.86) }

    private func open() {
        withAnimation(spring) { model.openFromPill() }
    }

    /// Up grows the player out of the pill, live. Down, only above the bar,
    /// swipes the music away; inline the slot is too small to swipe safely
    /// beside two tab buttons, so it never dismisses.
    private var drag: some Gesture {
        // `.global`, as the player's own drag: the overlay growing from the
        // slot tracks the finger in screen space.
        DragGesture(minimumDistance: 8, coordinateSpace: .global)
            .onChanged { value in
                player.drag.offset = model.pillOpensCard ? max(-value.translation.height, 0) : 0
            }
            .onEnded { value in
                let velocity = value.predictedEndTranslation.height - value.translation.height
                let opens = model.pillOpensCard && (player.drag.offset > 60 || velocity < -60)
                let dismisses = !isInline && (value.translation.height > 40 || velocity > 60)
                withAnimation(spring) {
                    player.drag.offset = 0
                    if opens { model.openFromPill() } else if dismisses { close() }
                }
            }
    }

    /// What the old ✕ did, for VoiceOver and Voice Control.
    private func close() {
        model.player.stop()
        model.releaseAppleMusicPill()
        player.dismiss()
    }
}

/// The pill's content for what is playing now: in the accessory, and in the
/// overlay's first frames as it grows out of the accessory.
struct NowPlayingPill: View {
    var isInline: Bool
    @Environment(AppModel.self) private var model

    var body: some View {
        PlayerPillContent(track: model.playingTrack, seed: model.openableSeed, repeatSong: model.openableRepeat,
                          isPreviewOnly: model.seedPlayer.seed == nil && model.appleMusicTrack == nil
                              && model.openableRepeat == nil,
                          plant: model.plantableAppleTrack.map { track in { model.seedPlayer.planting = track } },
                          isInline: isInline)
            .environment(\.colorScheme, .dark)
    }
}

/// The player's surface behind the accessory's pill, so the pill is the same
/// object as the card it opens into.
///
/// The system's accessory glass follows the app's appearance and is pale in
/// light mode, so a dark base stands in for the player's dark glass. Bled past
/// the content to the capsule's edge where the slot allows it: above the bar
/// the glass is a few points taller than the content; inline the system clips
/// to the content, which leaves a rim of its own glass.
struct NowPlayingPillWash: View {
    var palette: ArtworkPalette
    @Environment(\.scenePhase) private var scenePhase

    private static let base = 0.55
    private static let bleed: CGFloat = 6

    var body: some View {
        ZStack {
            Color.black.opacity(Self.base)
            LavaLampBackground(palette: palette, isAnimating: scenePhase == .active)
                .opacity(NowPlayingWash.opacity)
            Color.black.opacity(NowPlayingWash.dimming)
        }
        .padding(-Self.bleed)
        .clipShape(.capsule)
        .allowsHitTesting(false)
    }
}
