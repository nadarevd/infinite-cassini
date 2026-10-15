import CoreLocation
import Foundation

/// The guest's seed between planting it (beat 6) and the account existing
/// (beat 7): the song and the spot, kept on the device and sent only once
/// there is an account to plant it as. Saved, so a relaunch does not lose it.
struct OnboardingV3HeldSeed: Codable, Equatable {
    var track: MusicTrack
    var latitude: Double
    var longitude: Double

    var coordinate: CLLocationCoordinate2D { .init(latitude: latitude, longitude: longitude) }

    private static let key = "meadow.onboardingV3.heldSeed"

    static func load(_ defaults: UserDefaults = .standard) -> Self? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(Self.self, from: $0) }
    }

    func save(_ defaults: UserDefaults = .standard) {
        // A seed that cannot be saved is still held in memory for this run.
        if let data = try? JSONEncoder().encode(self) { defaults.set(data, forKey: Self.key) }
    }

    static func clear(_ defaults: UserDefaults = .standard) { defaults.removeObject(forKey: key) }
}

/// Beat 6: where the seed goes and whether it has been planted. Pure.
struct OnboardingV3Planting: Equatable {
    enum Location: Equatable {
        case unasked
        /// The system prompt is up, or a fix is on its way.
        case asking
        case located
        /// Denied or restricted: the seed waits, and the flow goes on.
        case denied
    }

    /// Hold this long to plant.
    static let holdDuration: Double = 1.2

    private(set) var location: Location = .unasked
    /// Where the seed goes: your position, or where the pin was moved to.
    private(set) var spot: CLLocationCoordinate2D?
    private(set) var isMovingPin = false
    private(set) var holdProgress: Double = 0
    private(set) var held: OnboardingV3HeldSeed?

    var isPlanted: Bool { held != nil }

    /// The seed cannot be planted here and now; it waits for later.
    func isWaiting(track: MusicTrack?) -> Bool { location == .denied || track == nil }

    var canPlant: Bool { location == .located && spot != nil && !isMovingPin && !isPlanted }

    mutating func ask() { if location == .unasked { location = .asking } }

    mutating func locate(_ coordinate: CLLocationCoordinate2D) {
        guard location != .denied else { return }
        location = .located
        if spot == nil { spot = coordinate }
    }

    mutating func deny() { location = .denied }

    mutating func startMovingPin() { if location == .located, !isPlanted { isMovingPin = true } }

    mutating func movePin(to coordinate: CLLocationCoordinate2D) {
        guard isMovingPin else { return }
        spot = coordinate
    }

    mutating func finishMovingPin() { isMovingPin = false }

    /// Advances a held press. True exactly once: when the seed is planted.
    @discardableResult
    mutating func hold(seconds: Double, track: MusicTrack?) -> Bool {
        guard canPlant, let track, let spot, seconds > 0 else { return false }
        holdProgress = min(1, holdProgress + seconds / Self.holdDuration)
        guard holdProgress >= 1 else { return false }
        held = OnboardingV3HeldSeed(track: track, latitude: spot.latitude, longitude: spot.longitude)
        return true
    }

    /// Letting go early drains the ring.
    mutating func release() { if !isPlanted { holdProgress = 0 } }
}

/// Beat 7: which parts of the account form show, and when it is complete.
struct OnboardingV3AccountForm: Equatable {
    enum Field: Equatable { case apple, email, name, handle, photo, age, terms, heard }

    var hasAccount: Bool
    var usesEmail = false

    /// An Apple account already has credentials and agreed to the terms with
    /// them, so the step shrinks to what Apple did not give.
    var fields: [Field] {
        if hasAccount { return [.name, .handle, .age] }
        let credentials: [Field] = usesEmail ? [.email] : [.apple]
        return credentials + [.name, .handle, .photo, .age, .terms, .heard]
    }

    /// What the form holds, reduced to what completeness depends on.
    struct Answers {
        var name = "", handle = ""
        var handleAllowed = false, emailValid = false
        var passwordLength = 0
        var confirmedAge = false, acceptedTerms = false
    }

    func isComplete(_ answers: Answers) -> Bool {
        guard SignupIdentity.isValid(name: answers.name, handle: answers.handle),
              answers.handleAllowed, answers.confirmedAge else { return false }
        if hasAccount { return true }
        // A guest makes the account here, with email (Apple makes it on tap).
        return usesEmail && answers.emailValid && answers.passwordLength >= 8 && answers.acceptedTerms
    }
}

/// What happens once the account exists, in order. Pure about the order;
/// the work is passed in, so tests count the calls.
enum OnboardingV3AfterAccount {
    /// Plants the held seed (if there is one) and sends the attribution.
    /// A failed plant keeps the seed held, to plant from the map later.
    @discardableResult
    static func run(held: OnboardingV3HeldSeed?,
                    plant: (OnboardingV3HeldSeed) async -> Bool,
                    attribute: () async -> Void) async -> Bool {
        var planted = false
        if let held {
            planted = await plant(held)
            if planted { OnboardingV3HeldSeed.clear() }
        }
        await attribute()
        return planted
    }
}

/// Where the sun is overhead, so the welcome globe faces the lit side of the
/// Earth whatever the hour. Accurate to a degree or two, which is plenty for
/// choosing a camera.
enum OnboardingV3Sun {
    static func subsolarPoint(at date: Date) -> CLLocationCoordinate2D {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .gmt
        let parts = calendar.dateComponents([.hour, .minute, .second], from: date)
        let hours = Double(parts.hour ?? 0) + Double(parts.minute ?? 0) / 60 + Double(parts.second ?? 0) / 3600
        let day = Double(calendar.ordinality(of: .day, in: .year, for: date) ?? 1)
        let declination = 23.44 * sin(2 * .pi * (day - 81) / 365)
        var longitude = (12 - hours) * 15
        if longitude > 180 { longitude -= 360 }
        if longitude < -180 { longitude += 360 }
        return CLLocationCoordinate2D(latitude: declination, longitude: longitude)
    }
}
