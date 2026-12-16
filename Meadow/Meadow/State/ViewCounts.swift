import Foundation

/// How many times posts have been seen, and the app's part in counting.
///
/// Every showing counts (061): a row on screen for a second, or a post
/// opened. Rows say what they showed; this gathers that into a report every
/// few seconds, and asks for the counts of what is on screen in one request
/// rather than one per row. No screen has to know about either.
///
/// A server without 061 fails the first two requests and is then left alone
/// for the session, and no count is shown.
@MainActor
@Observable
final class ViewCounts {
    /// Views per post. Absent until asked for; zero when never seen.
    private(set) var posts: [UUID: Int] = [:]
    /// What each post quotes (062), asked for with the counts: the same rows
    /// want both. Absent for a post that quotes nothing.
    private(set) var quotes: [UUID: QuotedPost] = [:]
    @ObservationIgnored private var quoteFailures = 0
    /// The server has answered a quote lookup, so it can take a quote. Quote
    /// is not offered before that: on a server without 062 the post would be
    /// written and then taken back.
    private(set) var canQuote = false

    @ObservationIgnored private var asked: Set<UUID> = []
    @ObservationIgnored private var wanted: Set<UUID> = []
    @ObservationIgnored private var seenPosts: Set<UUID> = []
    @ObservationIgnored private var seenComments: Set<UUID> = []
    /// When each thing was last counted, so scrolling back and forth over one
    /// post is not a view each time.
    @ObservationIgnored private var lastCounted: [UUID: Date] = [:]
    @ObservationIgnored private var loading: Task<Void, Never>?
    @ObservationIgnored private var reporting: Task<Void, Never>?
    @ObservationIgnored private var failures = 0

    private static let recount: TimeInterval = 60
    private var isOff: Bool { failures >= 2 }
    private var quotesOff: Bool { quoteFailures >= 2 }

    /// A post's row is on screen and would like its count.
    func want(_ id: UUID, in model: AppModel) {
        guard !(isOff && quotesOff), !model.needsAuthentication, asked.insert(id).inserted else { return }
        wanted.insert(id)
        guard loading == nil else { return }
        loading = Task { [weak self] in
            // A screenful of rows appears in one frame: one request for all.
            try? await Task.sleep(for: .milliseconds(250))
            await self?.load(from: model.backend)
        }
    }

    func saw(post id: UUID, by author: UUID, in model: AppModel) {
        guard count(id, by: author, in: model) else { return }
        seenPosts.insert(id)
        if let known = posts[id] { posts[id] = known + 1 }
        schedule(model)
    }

    func saw(comment id: UUID, by author: UUID, in model: AppModel) {
        guard count(id, by: author, in: model) else { return }
        seenComments.insert(id)
        schedule(model)
    }

    /// Sends what is waiting now: the app is leaving the foreground.
    func flush(in model: AppModel) {
        reporting?.cancel()
        reporting = nil
        guard !model.needsAuthentication else { return }
        Task { await report(to: model.backend) }
    }

    /// Another account, or none: counts are asked for again, and nothing seen
    /// by the last person is reported as the next.
    func reset() {
        loading?.cancel(); loading = nil
        reporting?.cancel(); reporting = nil
        posts = [:]; quotes = [:]; asked = []; wanted = []
        quoteFailures = 0
        seenPosts = []; seenComments = []; lastCounted = [:]
        failures = 0
    }

    // MARK: -

    /// Whether this showing counts: signed in, somebody else's, and not
    /// already counted in the last minute. The server ignores your own too.
    private func count(_ id: UUID, by author: UUID, in model: AppModel) -> Bool {
        guard !isOff, !model.needsAuthentication, author != model.me?.id else { return false }
        if let last = lastCounted[id], Date.now.timeIntervalSince(last) < Self.recount { return false }
        lastCounted[id] = .now
        return true
    }

    private func schedule(_ model: AppModel) {
        if seenPosts.count + seenComments.count >= 40 {
            flush(in: model)
            return
        }
        guard reporting == nil else { return }
        reporting = Task { [weak self] in
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled else { return }
            self?.reporting = nil
            await self?.report(to: model.backend)
        }
    }

    private func load(from backend: MeadowBackend) async {
        loading = nil
        // 60, because the quote lookup puts the ids in a URL.
        let ids = Array(wanted.prefix(60))
        wanted.subtract(ids)
        guard !ids.isEmpty else { return }
        if !isOff {
            do {
                let counts = try await backend.viewCounts(posts: ids)
                failures = 0
                for id in ids {
                    // Whatever was counted here while the request was out stays.
                    posts[id] = max(counts[id] ?? 0, posts[id] ?? 0)
                }
            } catch {
                failures += 1
            }
        }
        if !quotesOff {
            do {
                let found = try await backend.quotes(for: ids)
                quoteFailures = 0
                canQuote = true
                quotes.merge(found) { _, new in new }
            } catch {
                quoteFailures += 1
            }
        }
        if !wanted.isEmpty, !(isOff && quotesOff) { await load(from: backend) }
    }

    private func report(to backend: MeadowBackend) async {
        let posts = Array(seenPosts.prefix(100))
        let comments = Array(seenComments.prefix(100))
        seenPosts.subtract(posts)
        seenComments.subtract(comments)
        guard !posts.isEmpty || !comments.isEmpty else { return }
        do {
            try await backend.recordViews(posts: posts, comments: comments)
            failures = 0
        } catch {
            // A missed report is a few views short, not worth a retry queue.
            failures += 1
        }
    }
}
