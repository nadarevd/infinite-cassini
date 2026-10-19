#if DEBUG
import Foundation

/// The nine beats of onboarding v3, in order (plan of 2026-10-14).
///
/// Each beat declares its own camera, chrome and copy here, so re-ordering or
/// re-timing the flow is an edit to this file and never to the views.
enum OnboardingV3Step: Int, CaseIterable, Comparable, Identifiable {
    case welcome = 1, flyIn, walk, collect, song, plant, account, notifications, land

    var id: Int { rawValue }

    static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }

    /// Where the one long-lived map camera sits for this beat.
    var shot: OnboardingV3Shot.Kind {
        switch self {
        case .welcome: .city
        case .flyIn, .walk, .collect, .song: .street
        case .plant, .account, .notifications, .land: .user
        }
    }

    /// Back is a swipe on the beats in the middle: the welcome and fly-in have
    /// nothing behind them, and the last beat is the app itself.
    var allowsBack: Bool { (3...8).contains(rawValue) }

    /// Skip leaves the demo world (2 to 4) for the song beat.
    var showsSkip: Bool { (2...4).contains(rawValue) }

    /// The progress stem's length, 0 on the welcome and 1 on landing.
    var progress: Double { Double(rawValue - 1) / Double(Self.allCases.count - 1) }

    var headline: String {
        switch self {
        case .welcome: "Every song has a place."
        case .flyIn: "Someone left a song here."
        case .walk: "Walk there to hear it."
        case .collect: "Kept in your garden."
        case .song: "Your turn. Pick a song."
        case .plant: "Plant it where you’re standing."
        case .account: "Make it yours."
        case .notifications: "Stay in the loop."
        case .land: "Start wandering."
        }
    }

    var subline: String {
        switch self {
        case .welcome: "Plant music on the map. Find what others left behind."
        case .flyIn: "Songs are planted in real places. This one is in Toronto’s Music Garden."
        case .walk: "Get within 50 metres and it opens."
        case .collect: "Every song you find stays with you."
        case .song: "Search for something that belongs here."
        case .plant: "Your seed waits here for the next person who passes."
        case .account: "A name, so people know who planted it."
        case .notifications: "Hear when someone collects your seed."
        case .land: "Your seed is on the map."
        }
    }

    var callToAction: String {
        switch self {
        case .welcome: "Take a quick tour"
        case .flyIn: "Find it"
        case .walk: "Walk"
        case .collect: "Collect"
        case .song: "Use this song"
        case .plant: "Use my location"
        case .account: "Create account"
        case .notifications: "Allow notifications"
        case .land: "Start wandering"
        }
    }
}

/// The flow's position and the way it last moved. Pure, so every rule is
/// tested without a view.
struct OnboardingV3Machine: Equatable {
    enum Entry: Equatable {
        /// "Take a quick tour": a guest until the account beat.
        case tour
        /// "Continue with Apple": the account exists before the first beat,
        /// so the account beat only asks for what Apple did not give.
        case apple
    }

    enum Direction: Equatable { case forward, back }

    private(set) var step: OnboardingV3Step = .welcome
    private(set) var direction: Direction = .forward
    private(set) var entry: Entry = .tour
    /// The beats visited on the way here, so Back returns to the beat the
    /// guest actually came from: after Skip, the song beat goes back to the
    /// fly-in it was skipped from, not to a collect that never happened.
    private var trail: [OnboardingV3Step] = []

    /// True from "Continue with Apple" on the welcome, or once Apple or
    /// email made the account on the account beat.
    private(set) var hasAccount = false
    /// "Start wandering" was tapped: the app takes over.
    private(set) var isFinished = false

    /// Begins the tour from the welcome, as a guest or with an Apple account.
    mutating func start(_ entry: Entry) {
        guard step == .welcome else { return }
        self.entry = entry
        hasAccount = entry == .apple
        advance()
    }

    /// Settings › Developer › Replay: the tour as a guest would see it, but
    /// the account beat only confirms the profile the account already has.
    mutating func replaying() { hasAccount = true }

    /// Apple on the account beat made the account; the form shrinks.
    mutating func accountMade() { hasAccount = true }

    /// Ends onboarding from the last beat.
    mutating func finish() { if step == .land { isFinished = true } }

    mutating func advance() {
        guard let next = OnboardingV3Step(rawValue: step.rawValue + 1) else { return }
        move(to: next)
    }

    mutating func back() {
        guard step.allowsBack, let previous = trail.popLast() else { return }
        step = previous
        direction = .back
    }

    /// Skip leaves the demo world for the song beat; elsewhere it does nothing.
    mutating func skip() {
        guard step.showsSkip else { return }
        move(to: .song)
    }

    private mutating func move(to target: OnboardingV3Step) {
        trail.append(step)
        step = target
        direction = .forward
    }
}
#endif
