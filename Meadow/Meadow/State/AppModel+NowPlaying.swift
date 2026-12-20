import Foundation

/// What the Now Playing pill shows and what it opens into.
///
/// Two views need this: the pill, which lives in the tab bar's accessory, and
/// the player overlay it grows into. Kept here rather than in either view so
/// they can never disagree about which seed a tap opens.
extension AppModel {
    /// The song actually playing, which is what the pill shows: the Music
    /// app's, else a Meadow preview's.
    var playingTrack: MusicTrack? { appleMusicTrack ?? player.nowPlaying }

    /// The seed the pill *could* open, whether or not it has been opened yet.
    /// A track played from a list carries its seed on the audio player rather
    /// than on `seedPlayer`. A Music app song carries your nearest planting of
    /// it, if you have one.
    var openableSeed: Seed? {
        seedPlayer.seed ?? appleMusicTrack.flatMap(nearestPlanting) ?? player.nowPlayingSeed
    }

    /// The profile song the pill could open, the way `openableSeed` is the
    /// seed. Only while that song is what is playing, and never over a seed.
    var openableRepeat: RepeatSong? {
        if let song = seedPlayer.repeatSong { return song }
        guard seedPlayer.seed == nil, appleMusicTrack == nil,
              let song = player.nowPlayingRepeat,
              player.isCurrent(song.track) else { return nil }
        return song
    }

    /// A Music app song with no seed behind it: the card offers to plant it
    /// instead of describing a seed that does not exist, and there is no page.
    var isUnplantedNowPlaying: Bool { appleMusicTrack != nil && openableSeed == nil }

    /// The Music app's song when it can be planted: unplanted, and a store
    /// song (a library-only one has no catalogue id for anyone to play).
    var plantableAppleTrack: MusicTrack? {
        guard isUnplantedNowPlaying, let track = appleMusicTrack,
              track.provider != .appleMusic, !systemMusic.isTrackStale else { return nil }
        return track
    }

    /// Whether `track` is the Music app's song, which the player drives as a
    /// remote: back, next and a scrubber, rather than a preview's play.
    ///
    /// By store id alone, as a planting is matched (`nearestPlanting`): a
    /// seed of this song may carry another provider than the Music app's
    /// copy, and keyed on the full id its card showed a preview's bar and a
    /// play that paused the Music app. Every remote check goes through here.
    func isAppleMusic(_ track: MusicTrack?) -> Bool {
        guard let track, let apple = appleMusicTrack else { return false }
        return apple.providerTrackID == track.providerTrackID
    }

    /// Whether the cover for `track` may still be on its way: the Music app's
    /// song while its catalogue copy is being looked up. The player keeps the
    /// last cover up meanwhile instead of a placeholder. `track` is nil in
    /// the moment a streamed song has no name yet, which is the same wait.
    func artworkPending(for track: MusicTrack?) -> Bool {
        guard appleMusicOwnsPill, systemMusic.isResolvingArtwork || systemMusic.isReadingItemArtwork
        else { return false }
        return track == nil || isAppleMusic(track)
    }

    /// The cover to show for `track`. For the Music app's song, the system
    /// player's own artwork when it was read for this very song (a handle,
    /// `ItemArtworkImages`), else the catalogue's; for anything else its own
    /// URL. A track still showing the last song's name gets the last song's
    /// catalogue cover, never the new item's. The cover, the pill's tint and
    /// the card's colours all read this, so they always agree.
    func artworkURL(for track: MusicTrack?) -> URL? {
        guard let track else { return nil }
        guard isAppleMusic(track) else { return track.artworkURL }
        return systemMusic.itemArtworkURL(for: track.providerTrackID) ?? track.artworkURL
    }

    /// The side the next cover slides in from, for a song change made with
    /// Meadow's own back and next. Nil (a crossfade) for anything else.
    func artworkDirection(for track: MusicTrack?) -> SkipDirection? {
        isAppleMusic(track) ? systemMusic.songDirection : nil
    }

    /// Whether the pill has anything bigger to become.
    var pillOpensCard: Bool { openableSeed != nil || openableRepeat != nil || isUnplantedNowPlaying }

    /// Stops the music and lets the pill go: a swipe away, or "Close" on the pill.
    func stopNowPlaying() {
        player.stop()
        releaseAppleMusicPill()
        seedPlayer.dismiss()
    }

    /// Tapping (or dragging up) the pill. Opens what is playing: its seed, its
    /// profile song, or the card that offers to plant it.
    func openFromPill() {
        if seedPlayer.isDescribing {
            seedPlayer.tapped()
        } else if let song = openableRepeat {
            seedPlayer.open(song)
        } else if let seed = openableSeed {
            open(seed)
        } else if isUnplantedNowPlaying {
            seedPlayer.set(.card)
        }
    }
}
