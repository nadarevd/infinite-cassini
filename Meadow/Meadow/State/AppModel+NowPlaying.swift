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
              track.provider != .appleMusic else { return nil }
        return track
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
