import Foundation

/// Why somebody is reporting something.
///
/// The list is short on purpose. A long menu of near-synonyms makes people
/// guess, and a guessed category is worse than a broad one — what a moderator
/// needs first is "somebody objected to this", and the reason only orders the
/// queue after that.
enum ReportReason: String, CaseIterable, Identifiable, Sendable {
    case spam
    case harassment
    case hate
    case sexual
    case violence
    case selfHarm = "self_harm"
    case illegal
    case impersonation
    case other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .spam:          return "Spam or scam"
        case .harassment:    return "Harassment or bullying"
        case .hate:          return "Hate speech"
        case .sexual:        return "Sexual content"
        case .violence:      return "Violence or threats"
        case .selfHarm:      return "Self-harm or suicide"
        case .illegal:       return "Illegal activity"
        case .impersonation: return "Pretending to be someone"
        case .other:         return "Something else"
        }
    }

    /// Shown under the title. Says what the category *is*, so the choice does
    /// not come down to which word sounds most severe.
    var detail: String {
        switch self {
        case .spam:          return "Repeated, misleading, or trying to sell something"
        case .harassment:    return "Targeting a person to upset or intimidate them"
        case .hate:          return "Attacking people for who they are"
        case .sexual:        return "Nudity or sexual content"
        case .violence:      return "Threatening or celebrating harm"
        case .selfHarm:      return "Somebody may be in danger"
        case .illegal:       return "Drugs, weapons, stolen goods"
        case .impersonation: return "Using someone else's name or photos"
        case .other:         return "Tell us in your own words"
        }
    }

    var symbol: String {
        switch self {
        case .spam:          return "envelope.badge.shield.half.filled"
        case .harassment:    return "person.crop.circle.badge.exclamationmark"
        case .hate:          return "hand.raised.slash"
        case .sexual:        return "eye.slash"
        case .violence:      return "exclamationmark.triangle"
        case .selfHarm:      return "heart.slash"
        case .illegal:       return "xmark.shield"
        case .impersonation: return "person.2.slash"
        case .other:         return "ellipsis.bubble"
        }
    }

    /// Reasons where the person reporting may themselves need help, and where
    /// showing a resource matters more than confirming the report was filed.
    var offersSupport: Bool { self == .selfHarm }
}

/// What is being reported.
///
/// One type instead of a method per content kind: the server takes a kind and
/// an id, so reporting something new later is a case here and nothing else.
enum ReportSubject: Hashable, Sendable {
    case activity(UUID)
    case comment(UUID)
    case profile(UUID)
    case seed(UUID)

    /// Matches the `subject_kind` check constraint on `content_reports`.
    var kind: String {
        switch self {
        case .activity: return "activity"
        case .comment:  return "comment"
        case .profile:  return "profile"
        case .seed:     return "seed"
        }
    }

    var id: UUID {
        switch self {
        case .activity(let id), .comment(let id), .profile(let id), .seed(let id):
            return id
        }
    }

    /// Named in the sheet, so somebody knows what they are about to report.
    var noun: String {
        switch self {
        case .activity: return "post"
        case .comment:  return "reply"
        case .profile:  return "account"
        case .seed:     return "seed"
        }
    }
}

/// What the viewer has done about one person.
///
/// Block and mute are separate on purpose, and the difference is the whole
/// design: a **block** is mutual and total — neither of you sees the other
/// anywhere, and they can tell, because your posts stop existing for them. A
/// **mute** is one-way and silent — their content leaves your feeds, nothing
/// about their experience changes, and they are never told.
///
/// An app that only offers block turns every mild annoyance into a
/// confrontation. Most people want the quiet one.
struct ModerationState: Hashable, Sendable {
    var isBlocked = false
    var isMuted = false
}

/// The person a moderation menu acts on, for surfaces that hold a comment or
/// a profile rather than an activity row.
extension SeedComment {
    var author: ActivityActor {
        ActivityActor(id: authorID, displayName: authorDisplayName,
                      handle: authorHandle, avatarURL: authorAvatarURL,
                      isCurator: authorIsCurator, isOfficial: authorIsOfficial,
                      badgeTier: authorBadgeTier, plusBadge: authorPlusBadge)
    }
}

extension UserProfile {
    var actor: ActivityActor {
        ActivityActor(id: id, displayName: displayName, handle: handle, avatarURL: avatarURL,
                      isPremium: isPremium, isCurator: isCurator, isOfficial: isOfficial,
                      badgeTier: questBadge, plusBadge: plusBadge)
    }
}

extension Activity {
    /// A planting is reported as the seed it is, not as the activity wrapping
    /// it — the seed is what a moderator has to look at and take off the map.
    var reportSubject: ReportSubject {
        switch payload {
        case .planted(let seed), .collected(let seed): return .seed(seed.id)
        case .reply:                                   return .comment(id)
        // A day of plantings is the planter's, so Report names the account.
        case .plantedDay:                              return .profile(actor.id)
        default:                                       return .activity(id)
        }
    }
}
