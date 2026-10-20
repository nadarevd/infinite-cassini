#if DEBUG
import Foundation

/// The welcome headline's city drum ("What's playing in *Toronto*?"): which
/// city shows, when the next one rolls in, and how long the roll takes.
/// Pure and driven by plain seconds, so the timing is tested without a view;
/// `OnboardingV3DrumLine` only draws it (Figma `Meadow/Onboarding`, spec
/// 569:2006).
struct OnboardingV3Drum: Equatable {
    /// The owner's order (Toronto first, the demo city), then the world. Loops.
    static let cities = [
        "Toronto", "New York", "Chicago", "Cupertino", "London", "Tokyo",
        "Frankfurt", "Paris", "Calgary", "Berlin", "Seoul", "Sydney", "Mexico City",
        "São Paulo", "Amsterdam", "Vancouver", "Montréal", "Los Angeles", "Lagos",
        "Mumbai", "Stockholm", "Melbourne"
    ]

    /// How a city changes: rolled on the drum, cross-faded with Reduce
    /// Motion, or not at all (VoiceOver, accessibility text sizes).
    enum Style: Equatable {
        case roll, fade, still

        /// Seconds a city holds before the next one comes in. A cross-fade
        /// holds longer: with no motion to follow, 1.9 s read as flicker.
        var hold: Double { self == .fade ? 3.0 : 1.9 }
        var change: Double { self == .fade ? 0.35 : 0.6 }
        /// The one roll onto the guest's own city is slower, so it lands.
        var landing: Double { self == .fade ? 0.35 : 0.8 }
    }

    enum Phase: Equatable {
        case holding(until: Double)
        case changing(until: Double)
        /// On the guest's own city, or paused: nothing is due.
        case stopped
    }

    let cities: [String]
    let style: Style
    private(set) var city: String
    /// The city rolling out (or last rolled out), drawn under the new one.
    private(set) var previous: String?
    /// Bumps once per change: the view's animation trigger.
    private(set) var changes = 0
    private(set) var phase: Phase
    /// Seconds the current change takes.
    private(set) var changeDuration: Double
    private(set) var isPaused = false
    private var index = 0
    private var home: String?
    private var isHome = false

    init(cities: [String] = Self.cities, style: Style, now: Double) {
        self.cities = cities.isEmpty ? ["Toronto"] : cities
        self.style = style
        city = self.cities[0]
        changeDuration = style.change
        phase = style == .still ? .stopped : .holding(until: now + style.hold)
    }

    /// When something is next due, if anything is.
    var nextChange: Double? {
        switch phase {
        case .holding(let until), .changing(let until): until
        case .stopped: nil
        }
    }

    /// Moves to `now`: starts a change once the hold is over, and starts the
    /// next hold once the change is done.
    mutating func tick(_ now: Double) {
        guard !isPaused else { return }
        switch phase {
        case .holding(let until) where now >= until:
            change(now)
        case .changing(let until) where now >= until:
            if isHome {
                phase = .stopped
            } else if home != nil {
                change(now)
            } else {
                phase = .holding(until: max(until, now) + style.hold)
            }
        default:
            break
        }
    }

    /// The guest's own city is known: the current change finishes, then one
    /// slower change lands on it and the drum stops there.
    mutating func land(on place: String, now: Double) {
        guard style != .still, !isHome, home == nil, !place.isEmpty else { return }
        if place == city, case .holding = phase {
            isHome = true
            phase = .stopped
            return
        }
        home = place
        if case .holding = phase, !isPaused { change(now) }
    }

    /// The scene went inactive or the view left: freeze on the city showing.
    /// A change under way completes at once, so there is nothing to catch up.
    mutating func pause() {
        guard !isPaused else { return }
        isPaused = true
        if case .changing = phase { phase = isHome ? .stopped : .holding(until: .infinity) }
    }

    /// Back on screen: a full hold on the current city, never a burst of the
    /// rolls missed while away. A landing still due rolls now.
    mutating func resume(_ now: Double) {
        guard isPaused else { return }
        isPaused = false
        guard !isHome, style != .still else { return }
        if home != nil {
            change(now)
        } else {
            phase = .holding(until: now + style.hold)
        }
    }

    private mutating func change(_ now: Double) {
        previous = city
        if let home {
            city = home
            self.home = nil
            isHome = true
            changeDuration = style.landing
        } else {
            index = (index + 1) % cities.count
            city = cities[index]
            changeDuration = style.change
        }
        changes += 1
        phase = .changing(until: now + changeDuration)
    }
}
#endif
