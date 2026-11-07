import Foundation

/// Something that happened *to you*.
///
/// The feed answers "what is happening"; this answers "what is happening to
/// me", and they are not the same question. `Activity` is authored by someone
/// and read by everyone; a notification is addressed to exactly one person and
/// stops mattering once they have seen it.
///
/// **One row per subject, not per event.** Twelve people liking a post is one
/// line that counts to twelve, not twelve lines — which is why `id` is derived
/// from what the notification is *about* rather than from the event that
/// created it. The store upserts on that id: a new like folds into the row
/// that is already there.
struct MeadowNotification: Identifiable, Hashable, Codable, Sendable {

    /// Deterministic, so the twelfth like finds the row the first one made.
    /// Built from `kind` and `subject` and nothing else — anything varying per
    /// event (a timestamp, the actor) would defeat the collapse.
    var id: String { "\(kind.key)/\(subject.key)" }

    var kind: Kind
    var subject: Subject

    /// Who did it, most recent first, and only as many as a row can show.
    /// Empty for milestones, which nobody did.
    var actors: [ActivityActor]

    /// How many people in total, which `actors` deliberately does not tell you:
    /// the row shows three faces whether it is three people or three hundred,
    /// and the count is the part that has to stay exact.
    var actorCount: Int

    /// When this last had something added to it. The sort key — a row that
    /// collapses has no single moment, and the newest event is the one that
    /// earns it a place at the top.
    var lastEventAt: Date

    var isRead: Bool = false

    // MARK: - Kinds

    /// What happened. Two families live here on purpose.
    ///
    /// Most kinds are *people doing things* and collapse over actors. Two —
    /// `trending` and `grew` — are milestones the world produced, with nobody
    /// to name. Rather than invent an actor for them, `actors` is simply empty
    /// and the copy is written not to need one.
    enum Kind: Hashable, Codable, Sendable {
        case liked
        case commented
        /// Someone answered your note or your comment (058).
        case replied
        case reposted
        case followed
        case pickedUp
        /// A seed is being collected unusually fast.
        case trending
        /// A seed reached a new growth stage. The stage is part of the identity,
        /// not a detail: growing into a Bloom and later into a Tree are two
        /// things that happened, and collapsing them would lose the first.
        case grew(Seed.GrowthStage)

        /// The server's spelling, from the inbox view or a push. Nil for a
        /// kind this build does not know yet.
        init?(key: String) {
            switch key {
            case "liked":       self = .liked
            case "commented":   self = .commented
            case "replied":     self = .replied
            case "reposted":    self = .reposted
            case "followed":    self = .followed
            case "pickedUp":    self = .pickedUp
            case "trending":    self = .trending
            case "grew.sprout": self = .grew(.sprout)
            case "grew.bloom":  self = .grew(.bloom)
            case "grew.tree":   self = .grew(.tree)
            default:            return nil
            }
        }

        var key: String {
            switch self {
            case .liked:            "liked"
            case .commented:        "commented"
            case .replied:          "replied"
            case .reposted:         "reposted"
            case .followed:         "followed"
            case .pickedUp:         "pickedUp"
            case .trending:         "trending"
            case .grew(let stage):  "grew.\(stage.rawValue)"
            }
        }

        /// A comment is the news: read under its post, quoted in the row.
        var isConversation: Bool { self == .commented || self == .replied }

        /// Whether this kind is made of people. Milestones are not, and a row
        /// that tries to show faces for one ends up showing an empty gap.
        var hasActors: Bool {
            switch self {
            case .trending, .grew: false
            default:               true
            }
        }

        var symbolName: String {
            switch self {
            case .liked:     "heart.fill"
            case .commented: "bubble.left.fill"
            case .replied:   "arrowshape.turn.up.left.fill"
            case .reposted:  "arrow.2.squarepath"
            case .followed:  "person.fill.badge.plus"
            case .pickedUp:  "basket.fill"
            case .trending:  "chart.line.uptrend.xyaxis"
            case .grew:      "leaf.fill"
            }
        }
    }

    // MARK: - Subjects

    /// The thing that was acted on, carrying just enough to draw the row
    /// without a second fetch. Denormalised for the same reason
    /// `ActivityActor` is: an inbox must not fan out into one request per line.
    enum Subject: Hashable, Codable, Sendable {
        /// A post or other activity, with a short excerpt to show.
        case post(id: UUID, excerpt: String)
        /// A planted seed, named by its song.
        case seed(id: UUID, title: String)
        /// You. What a follow is about — there is no object but the person.
        case you

        var key: String {
            switch self {
            case .post(let id, _): "post.\(id.uuidString)"
            case .seed(let id, _): "seed.\(id.uuidString)"
            case .you:             "you"
            }
        }

        /// The server's columns, from the inbox view or a push.
        init?(wireKind: String, id: UUID?, title: String?) {
            switch wireKind {
            case "you":  self = .you
            case "post": guard let id else { return nil }; self = .post(id: id, excerpt: title ?? "")
            case "seed": guard let id else { return nil }; self = .seed(id: id, title: title ?? "a seed")
            default:     return nil
            }
        }

        /// Where tapping the row should go, when there is somewhere to go.
        var postID: UUID? { if case .post(let id, _) = self { id } else { nil } }
        var seedID: UUID? { if case .seed(let id, _) = self { id } else { nil } }

        /// How the server spells this subject. Sent as its own column when
        /// marking read, rather than the server taking apart a composite id
        /// the client assembled — string surgery in SQL is a parser nobody
        /// owns, and `key` exists for SwiftUI's benefit, not the database's.
        var wireKind: String {
            switch self {
            case .post: "post"
            case .seed: "seed"
            case .you:  "you"
            }
        }

        /// Null for `you`, which is about a person and not a thing.
        var wireID: UUID? {
            switch self {
            case .post(let id, _): id
            case .seed(let id, _): id
            case .you:             nil
            }
        }
    }
}

// MARK: - Copy

extension MeadowNotification {

    /// The line a person reads.
    ///
    /// Owned by the model, not the row, for the same reason `SeedReach` owns
    /// its labels: this exact sentence has to appear in two places — the inbox
    /// and, later, a push payload built on the server from the same event — and
    /// two copies of it would drift within a release.
    var message: String { message(calling: nil) }

    /// The sentence with the subject named more precisely than the payload
    /// can ("your photo" rather than "your post"), once the row knows it.
    func message(calling subject: String?) -> String {
        let action = action(calling: subject)
        return kind.hasActors ? "\(actorPhrase) \(action)" : action
    }

    /// The sentence without the people, so a row can set their names in bold.
    func action(calling subject: String? = nil) -> String {
        let name = subject ?? subjectName
        switch kind {
        case .liked:     return "liked \(name)"
        case .commented: return "commented on \(name)"
        case .replied:   return "replied to you"
        case .reposted:  return "reposted \(name)"
        case .followed:  return "followed you"
        case .pickedUp:  return "picked up \(name)"
        // No actor: the subject opens the sentence, so it is capitalised.
        case .trending:  return "\(name.capitalizedFirst) is gaining traction"
        case .grew(let stage): return "\(name.capitalizedFirst) grew into a \(stage.label)"
        }
    }

    /// "Ana", "Ana and Ben", "Ana and 4 others".
    ///
    /// Two names before it starts counting: three names is already a list
    /// nobody reads, and the count carries the scale better than the third name
    /// ever did.
    ///
    /// Plain `String` rather than `Text` with `inflect:` markup, deliberately.
    /// The server has to produce this same sentence for a push payload, where
    /// there is no `Text` to inflect it — so the one plural is spelled out here
    /// and both channels read from one rule.
    var actorPhrase: String {
        guard kind.hasActors else { return "" }
        let names = actors.map(\.displayName)
        switch (names.count, actorCount) {
        case (0, _):
            return "Someone"
        case (_, 1):
            return names[0]
        case (_, 2) where names.count >= 2:
            return "\(names[0]) and \(names[1])"
        default:
            let others = actorCount - 1
            return "\(names[0]) and \(others) \(others == 1 ? "other" : "others")"
        }
    }

    /// What the subject is called mid-sentence.
    ///
    /// A post is "your post" rather than its own text: the row already shows
    /// the excerpt underneath, and quoting it inside the sentence as well
    /// reads as a stutter — and truncates badly the moment the post is long.
    var subjectName: String {
        switch subject {
        case .seed(_, let title): "“\(title)”"
        case .post:               "your post"
        case .you:                "you"
        }
    }

    /// The post's own words, for the row's second line. Nil when there is
    /// nothing to quote.
    var excerpt: String? {
        if case .post(_, let excerpt) = subject, !excerpt.isEmpty { return excerpt }
        return nil
    }

    /// Folds a newer event for the same subject into this row.
    ///
    /// The actor list is a most-recent-first window, so a repeat actor moves to
    /// the front rather than being added twice — the same person liking,
    /// unliking and liking again must not read as two people.
    mutating func absorb(actor: ActivityActor?, at date: Date, actorsShown: Int = 3) {
        if let actor {
            if let existing = actors.firstIndex(of: actor) {
                actors.remove(at: existing)
            } else {
                actorCount += 1
            }
            actors.insert(actor, at: 0)
            actors = Array(actors.prefix(actorsShown))
        }
        lastEventAt = max(lastEventAt, date)
        isRead = false
    }
}

private extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
