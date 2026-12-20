import AVFoundation
import MediaPlayer
import SwiftUI

// The remote for the Music app's own song: back, play and pause, next, a
// scrubber and the system volume. Previews keep their read-only bar and lone
// play button; a thirty second clip has no queue to skip through and nothing
// worth seeking in.

/// The card's and the page's controls for the Music app's song: the scrubber,
/// then back, play and next, then (where there is room) the volume.
struct AppleMusicControls: View {
    var track: MusicTrack
    var showsVolume = false

    var body: some View {
        VStack(spacing: 6) {
            PlayerScrubber()
            PlayerTransportRow(track: track)
            if showsVolume, !AudioRoute.shared.isAirPlay {
                SystemVolumeRow(topInset: 8)
            }
        }
    }
}

/// Where the Music app is in its song, draggable. Seeks once, on release,
/// rather than on every frame: each seek is a round trip to the media server.
///
/// Looks like `PlaybackProgressBar` at rest so the card does not change shape
/// between a preview and a song. The touch area runs 19pt past the 6pt bar
/// on each side, a 44pt target without taking more room.
///
/// Only a sideways drag scrubs. It runs alongside the card's drag and the
/// page's scroll rather than over them, so an up or down drag that starts on
/// the bar still moves the card or scrolls, and a stray tap seeks nothing.
/// A live stream reports no length and cannot be seeked, so it has no bar.
struct PlayerScrubber: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// What the finger on the bar is doing, decided once at its first 8pt:
    /// scrubbing (at a position) or passing through to the card or scroll.
    /// Gesture state, so a drag the system cancels resets it too.
    @GestureState private var scrub: Scrub?

    private enum Scrub: Equatable {
        case scrubbing(TimeInterval)
        case passing
    }

    private var scrubbing: TimeInterval? {
        if case .scrubbing(let position) = scrub { position } else { nil }
    }

    private var music: SystemMusicNowPlaying { model.systemMusic }
    private var duration: TimeInterval { max(0, music.current?.duration ?? 0) }
    private var position: TimeInterval { scrubbing ?? music.elapsed }

    private var progress: CGFloat {
        guard duration > 0 else { return 0 }
        return CGFloat(min(max(position / duration, 0), 1))
    }

    var body: some View {
        if duration > 0 { bar }
    }

    private var bar: some View {
        VStack(spacing: 4) {
            GeometryReader { bar in
                Capsule()
                    .fill(.white.opacity(0.2))
                    .overlay(alignment: .leading) {
                        Capsule()
                            .fill(.white)
                            .frame(width: bar.size.width * progress)
                    }
                    // Thicker under the finger, as the system's scrubbers do.
                    .scaleEffect(y: scrubbing == nil ? 1 : 1.6)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: scrubbing == nil)
                    // Glides between polls, but follows the finger exactly.
                    .animation(scrubbing == nil ? .linear(duration: 0.5) : nil, value: progress)
                    .contentShape(Rectangle().inset(by: -19))
                    .simultaneousGesture(scrub(width: bar.size.width))
                    // Also on a cancelled touch, which never reaches onEnded.
                    .onChange(of: scrub == nil) { _, ended in
                        if ended { model.seedPlayer.drag.isScrubbing = false }
                    }
            }
            .frame(height: 6)

            HStack {
                Text(PlayerClock.text(position))
                Spacer(minLength: 8)
                Text("- \(PlayerClock.text(max(0, duration - position)))")
            }
            .scaledFont(12, weight: .medium, relativeTo: .caption)
            .monospacedDigit()
            .foregroundStyle(.white.opacity(0.4))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Song position")
        .accessibilityValue("\(PlayerClock.text(position)) of \(PlayerClock.text(duration))")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: music.seek(to: music.elapsed + 10)
            case .decrement: music.seek(to: music.elapsed - 10)
            @unknown default: break
            }
        }
    }

    /// Decided once, at the first 8pt: a sideways start scrubs for the rest
    /// of the touch, however it wobbles, and tells the card's drag to sit it
    /// out (`PlayerDrag.isScrubbing`); anything else passes through and never
    /// seeks, even if it drifts sideways by the end.
    private func scrub(width: CGFloat) -> some Gesture {
        let drag = model.seedPlayer.drag
        return DragGesture(minimumDistance: 8, coordinateSpace: .local)
            .updating($scrub) { value, state, _ in
                if state == nil {
                    let scrubs = PlayerClock.isScrub(value.translation)
                    state = scrubs ? .scrubbing(0) : .passing
                    if scrubs { drag.isScrubbing = true }
                }
                guard state != .passing else { return }
                state = .scrubbing(PlayerClock.position(x: value.location.x, width: width, duration: duration))
            }
            .onEnded { value in
                // Cleared when the gesture state resets, after this and after
                // the card's own onEnded has seen it.
                guard drag.isScrubbing else { return }
                music.seek(to: PlayerClock.position(x: value.location.x, width: width, duration: duration))
            }
    }
}

/// The scrubber's arithmetic, apart so it can be tested.
enum PlayerClock {
    /// A drag that means "scrub": more sideways than up or down. Anything
    /// else belongs to the card's drag or the page's scroll.
    static func isScrub(_ translation: CGSize) -> Bool {
        abs(translation.width) > abs(translation.height)
    }

    /// The song position under `x` on a bar `width` wide, clamped to the song.
    static func position(x: CGFloat, width: CGFloat, duration: TimeInterval) -> TimeInterval {
        guard width > 0, duration > 0 else { return 0 }
        return duration * Double(min(max(x / width, 0), 1))
    }

    /// "3:07", whole seconds rounded down.
    static func text(_ seconds: TimeInterval) -> String {
        let whole = Int(max(0, seconds.isFinite ? seconds : 0).rounded(.down))
        return Duration.seconds(whole).formatted(.time(pattern: .minuteSecond))
    }
}

/// Back, play or pause, next, for the card and the page.
struct PlayerTransportRow: View {
    var track: MusicTrack

    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(spacing: 28) {
            PlayerSkipButton(direction: .backward, glyph: 24) { model.systemMusic.skipBack() }
            PlayerPlayButton(track: track, size: 52, style: .veil)
            PlayerSkipButton(direction: .forward, glyph: 24) { model.systemMusic.skipToNext() }
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity)
    }
}

/// Back or next: a bare glyph in a 44pt target, in the pill and the card.
struct PlayerSkipButton: View {
    var direction: SkipDirection
    var glyph: CGFloat
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: direction == .forward ? "forward.fill" : "backward.fill")
                .font(.system(size: glyph, weight: .semibold))
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(direction == .forward ? "Next song" : "Back")
        .accessibilityHint(direction == .forward ? "" : "Starts the song again, or goes to the one before")
    }
}

/// The system volume, between a quiet and a loud speaker.
///
/// `MPVolumeView` is the only way an app may set it. It draws nothing in the
/// Simulator, and on a phone it hides its slider while audio plays over
/// AirPlay, whose volume the phone does not own. Callers leave the row out
/// then (`AudioRoute`) rather than show two speakers with a gap between them.
struct SystemVolumeRow: View {
    /// Space above the row.
    var topInset: CGFloat = 0

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "speaker.fill")
                .accessibilityHidden(true)
            SystemVolumeSlider()
                .frame(height: 44)
            Image(systemName: "speaker.wave.3.fill")
                .accessibilityHidden(true)
        }
        .font(.system(size: 12, weight: .semibold))
        .foregroundStyle(.white.opacity(0.55))
        .padding(.top, topInset)
    }
}

/// Whether audio is going to AirPlay, where `MPVolumeView` hides its slider.
/// Shared and observed, so whoever places a `SystemVolumeRow` can leave it
/// out (and its spacing with it) rather than the row hiding inside a gap.
@MainActor
@Observable
final class AudioRoute {
    static let shared = AudioRoute()

    private(set) var isAirPlay = AudioRoute.readIsAirPlay()
    @ObservationIgnored private var observer: NSObjectProtocol?

    private init() {
        observer = NotificationCenter.default.addObserver(
            forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { AudioRoute.shared.refresh() }
        }
    }

    private func refresh() {
        let now = Self.readIsAirPlay()
        if now != isAirPlay { isAirPlay = now }
    }

    private nonisolated static func readIsAirPlay() -> Bool {
        AVAudioSession.sharedInstance().currentRoute.outputs.contains { $0.portType == .airPlay }
    }
}

/// The slider itself. VoiceOver reads it as the system's own volume control.
private struct SystemVolumeSlider: UIViewRepresentable {
    func makeUIView(context: Context) -> MPVolumeView {
        let view = MPVolumeView(frame: .zero)
        // AirPlay belongs to Control Center; here it would be a stray icon.
        view.showsRouteButton = false
        view.tintColor = .white
        return view
    }

    func updateUIView(_ view: MPVolumeView, context: Context) {}
}

/// What fits in the pill beside the title, for the Music app's song.
///
/// The pill already holds the cover, the title and sometimes the plant leaf.
/// Each control takes a 44pt target; they drop back first, then next, until
/// the title keeps `minimumTitle` to show a few words. Pure, so
/// `PlayerTransportTests` checks small and large phones.
enum PillTransport {
    enum Control: Equatable { case back, playPause, next }

    static let target: CGFloat = 44
    static let spacing: CGFloat = 8
    static let minimumTitle: CGFloat = 100
    /// The pill's leading inset and cover.
    static let leading: CGFloat = 10 + 32

    static func controls(width: CGFloat, hasPlant: Bool) -> [Control] {
        // Cover to title, title to controls, and the leaf with its gap.
        let fixed = leading + spacing * 2 + (hasPlant ? target + spacing : 0)
        let options: [[Control]] = [[.back, .playPause, .next], [.playPause, .next]]
        for option in options where width - fixed - CGFloat(option.count) * target >= minimumTitle {
            return option
        }
        return [.playPause]
    }
}
