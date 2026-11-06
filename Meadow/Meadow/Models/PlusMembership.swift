import Foundation

/// Which Meadow+ badge a name carries. The server decides it for everybody
/// else (`badge_kind`, null for free accounts and for members who hide their
/// badges), so the app never infers it from a subscription flag.
enum PlusBadgeKind: String, Codable, Hashable, Sendable {
    case plus
    case founding
}

/// Your own Meadow+ state, as the server's `my_plus()` reports it. The server
/// is the source of truth: it verified the App Store transaction, and it is
/// what decides planting limits. StoreKit is only a fast local hint
/// (`PlusEntitlement.isMember`).
struct PlusMembership: Equatable, Sendable {
    enum Status: String, Codable, Sendable {
        case free, plus, founding
    }

    var status: Status
    var expiresAt: Date?
    var foundingNumber: Int?
    var foundingSince: Date?
    var showBadges: Bool
    var inTrial: Bool
    var willRenew: Bool
    var productID: String?

    static let free = PlusMembership(status: .free, expiresAt: nil, foundingNumber: nil,
                                     foundingSince: nil, showBadges: true, inTrial: false,
                                     willRenew: false, productID: nil)

    /// Founding membership never lapses; a paid one lapses at `expiresAt`.
    func isMember(at now: Date = .now) -> Bool {
        switch status {
        case .free: return false
        case .founding: return true
        case .plus: return expiresAt.map { $0 > now } ?? true
        }
    }

    /// The badge your own name carries, by the same rule the server applies
    /// to everybody else's.
    func badge(at now: Date = .now) -> PlusBadgeKind? {
        guard showBadges, isMember(at: now) else { return nil }
        return status == .founding ? .founding : .plus
    }
}

extension PlusMembership: Codable {
    /// `my_plus()`'s columns. Tolerant like `UserProfile`: a server that adds
    /// a column must not make the app forget your membership.
    private enum CodingKeys: String, CodingKey {
        case status = "plus_status"
        case expiresAt = "plus_expires_at"
        case foundingNumber = "founding_number"
        case foundingSince = "founding_since"
        case showBadges = "show_badges"
        case inTrial = "in_trial"
        case willRenew = "will_renew"
        case productID = "product_id"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func value<T: Decodable>(_ key: CodingKeys, _ fallback: T) -> T {
            (try? c.decodeIfPresent(T.self, forKey: key)).flatMap { $0 } ?? fallback
        }
        status = value(.status, .free)
        expiresAt = value(.expiresAt, nil)
        foundingNumber = value(.foundingNumber, nil)
        foundingSince = value(.foundingSince, nil)
        showBadges = value(.showBadges, true)
        inTrial = value(.inTrial, false)
        willRenew = value(.willRenew, false)
        productID = value(.productID, nil)
    }
}

#if DEBUG
extension PlusMembership {
    /// Developer states for screenshots and previews: "free", "trial",
    /// "plus", "founding". Nil for anything else (the server's answer).
    static func simulated(_ name: String?, now: Date = .now) -> PlusMembership? {
        let week = now.addingTimeInterval(7 * 86_400)
        switch name {
        case "free": return .free
        case "trial":
            return PlusMembership(status: .plus, expiresAt: week, foundingNumber: nil, foundingSince: nil,
                                  showBadges: true, inTrial: true, willRenew: true,
                                  productID: SubscriptionPlanID.yearly)
        case "plus":
            return PlusMembership(status: .plus, expiresAt: now.addingTimeInterval(300 * 86_400), foundingNumber: nil,
                                  foundingSince: nil, showBadges: true, inTrial: false, willRenew: true,
                                  productID: SubscriptionPlanID.yearly)
        case "founding":
            return PlusMembership(status: .founding, expiresAt: nil, foundingNumber: 142,
                                  foundingSince: Calendar.current.date(from: DateComponents(year: 2026, month: 3, day: 3)),
                                  showBadges: true, inTrial: false, willRenew: false, productID: nil)
        default: return nil
        }
    }
}
#endif

enum SubscriptionPlanID {
    static let yearly = "com.dnadarevic.meadow.plus.yearly"
    static let monthly = "com.dnadarevic.meadow.plus.monthly"
}

/// The one entitlement rule. The server's answer wins when there is one;
/// StoreKit only fills the gap while a fresh purchase is still on its way to
/// the server (or the server cannot be reached), so a person who just paid
/// is never told they have not. Once the server has refused this Apple
/// Account's subscription for the signed-in account (it belongs to another
/// Meadow account), StoreKit no longer speaks for this one.
enum PlusEntitlement {
    static func isMember(server: PlusMembership?, storeKitActive: Bool, storeKitRefused: Bool = false,
                         now: Date = .now) -> Bool {
        if let server, server.isMember(at: now) { return true }
        return storeKitActive && !storeKitRefused
    }
}

/// Which Meadow account the server refused this Apple Account's
/// subscription for (`other_account`). Kept until the server says that
/// account is a member, or until it signs out; another account signing in
/// is not covered by it, so StoreKit's hint works there again.
struct PlusRefusalMemory: Equatable {
    private(set) var account: UUID?

    init(account: UUID? = nil) { self.account = account }

    /// Kept across launches, so a relaunch shows the same Free before the
    /// server (or the quiet launch sync) has answered again.
    static let defaultsKey = "meadow.plusRefusedAccount"

    static func load(from defaults: UserDefaults = .standard) -> PlusRefusalMemory {
        PlusRefusalMemory(account: defaults.string(forKey: defaultsKey).flatMap(UUID.init(uuidString:)))
    }

    func save(to defaults: UserDefaults = .standard) {
        if let account { defaults.set(account.uuidString, forKey: Self.defaultsKey) }
        else { defaults.removeObject(forKey: Self.defaultsKey) }
    }

    mutating func refused(_ refusal: PlusSyncError, account: UUID?) {
        if refusal == .otherAccount, let account { self.account = account }
    }

    mutating func serverAnswered(_ membership: PlusMembership, now: Date = .now) {
        if membership.isMember(at: now) { account = nil }
    }

    mutating func forget() { account = nil }

    func applies(to account: UUID?) -> Bool {
        account != nil && account == self.account
    }
}

/// The server's last answer for each account on this device: member or
/// not. Lets StoreKit's hint speak before the server answers at launch, but
/// only for an account the server has already called a member.
struct PlusLastAnswerMemory: Equatable {
    private(set) var members: [String: Bool]

    init(members: [String: Bool] = [:]) { self.members = members }

    static let defaultsKey = "meadow.plusLastKnownMember"

    static func load(from defaults: UserDefaults = .standard) -> PlusLastAnswerMemory {
        PlusLastAnswerMemory(members: defaults.dictionary(forKey: defaultsKey) as? [String: Bool] ?? [:])
    }

    func save(to defaults: UserDefaults = .standard) {
        defaults.set(members, forKey: Self.defaultsKey)
    }

    mutating func serverAnswered(_ membership: PlusMembership, account: UUID?, now: Date = .now) {
        guard let account else { return }
        members[account.uuidString] = membership.isMember(at: now)
    }

    func wasMember(_ account: UUID?) -> Bool {
        account.flatMap { members[$0.uuidString] } ?? false
    }
}

/// Whether StoreKit's active state may stand in for the server. Not when
/// the server refused it for this account, and not when the server already
/// says free and nothing was bought in this session: an Apple Account's
/// subscription can belong to another Meadow account, and only a sync
/// tells. Before the server answers, only a purchase made in this session
/// for this account, or the server's last answer for this account being
/// member, keeps the hint; anything else waits for the server.
enum PlusStoreKitHint {
    static func counts(server: PlusMembership?, refused: Bool, purchasedThisSession: Bool,
                       lastKnownMember: Bool, now: Date = .now) -> Bool {
        if refused { return false }
        guard let server else { return purchasedThisSession || lastKnownMember }
        return server.isMember(at: now) || purchasedThisSession
    }

    /// Send the device's transaction to the server: StoreKit says active,
    /// the server says free, and this account has not been sent it yet.
    static func shouldSync(server: PlusMembership?, storeKitActive: Bool, alreadySent: Bool,
                           now: Date = .now) -> Bool {
        guard storeKitActive, !alreadySent, let server else { return false }
        return !server.isMember(at: now)
    }
}

/// What every Meadow+ label shows (the Settings row, the Meadow+ screen's
/// header, plan and dates). One rule for all of them: StoreKit's plan and
/// dates only speak when its hint counts (`PlusStoreKitHint`), so an
/// account refused for another account's subscription reads Free
/// everywhere, whatever StoreKit loaded and whenever.
struct PlusDisplay: Equatable {
    enum Shape: Equatable { case founding, paid, free }

    let shape: Shape
    /// The plan's product ID to name, if any.
    let productID: String?
    /// StoreKit is ahead of the server (a fresh purchase): its dates win.
    let storeKitLeads: Bool

    init(server: PlusMembership?, storeKitActive: Bool, storeKitPlan: String?, storeKitRefused: Bool,
         now: Date = .now) {
        let storeKitSpeaks = storeKitActive && !storeKitRefused
        if server?.status == .founding {
            shape = .founding
        } else {
            shape = PlusEntitlement.isMember(server: server, storeKitActive: storeKitActive,
                                             storeKitRefused: storeKitRefused, now: now) ? .paid : .free
        }
        storeKitLeads = storeKitSpeaks && server?.isMember(at: now) != true
        productID = shape == .free ? nil
            : (storeKitLeads ? nil : server?.productID) ?? (storeKitSpeaks ? storeKitPlan : nil)
    }

    /// The Settings row's value.
    var rowLabel: String {
        switch shape {
        case .founding: return "Founding"
        case .paid: return planTitle ?? "Meadow+"
        case .free: return "Free"
        }
    }

    var planTitle: String? {
        productID.flatMap(SubscriptionStore.Plan.init(rawValue:))?.title
    }
}

/// What Restore Purchases says. A refusal for another account is that
/// account's message, never "restored" and never "not found": refused in
/// this attempt, or remembered from an earlier one (the quiet launch sync)
/// while StoreKit still holds the subscription. "Not found" is only for an
/// Apple Account with nothing active.
enum PlusRestoreOutcome {
    static func restored(refusal: PlusSyncError?, rememberedRefused: Bool = false, storeKitActive: Bool = false,
                         isPremium: Bool) throws -> Bool {
        if let refusal = otherAccount(refusal: refusal, rememberedRefused: rememberedRefused,
                                      storeKitActive: storeKitActive) { throw refusal }
        return isPremium
    }

    /// The other-account refusal to show, if any. Purchase uses it too.
    static func otherAccount(refusal: PlusSyncError?, rememberedRefused: Bool,
                             storeKitActive: Bool) -> PlusSyncError? {
        if refusal == .otherAccount || (rememberedRefused && storeKitActive) { return .otherAccount }
        return nil
    }
}

/// Which badges a name shows. Everybody else's come from the server, which
/// already hides them for free accounts and for members who turned badges
/// off. Your own come from your live membership and quest board, so a change
/// shows everywhere at once; when you are free or hide your badges, your name
/// carries none anywhere (your rank is then only on your own profile).
enum NameBadgeRules {
    struct Shown: Equatable {
        var plus: PlusBadgeKind?
        var rank: RankTier?
    }

    static func shown(serverPlus: PlusBadgeKind?, serverRank: RankTier?,
                      isMe: Bool, mine: MyRankBadge?) -> Shown {
        guard isMe, let mine else { return Shown(plus: serverPlus, rank: serverRank) }
        guard mine.knowsMembership else { return Shown(plus: serverPlus, rank: mine.tier) }
        guard let plus = mine.plus else { return Shown(plus: nil, rank: nil) }
        return Shown(plus: plus, rank: mine.tier)
    }

    /// The private line under your own name: your rank, when your name does
    /// not show it to anybody else.
    static func privateRank(tier: RankTier?, publicBadge: PlusBadgeKind?) -> RankTier? {
        publicBadge == nil ? tier : nil
    }
}
