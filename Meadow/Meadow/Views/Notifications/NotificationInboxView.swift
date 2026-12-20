import SwiftUI

/// Everything that has happened to you, newest first.
///
/// One view for both ways in: the Feed's bell opens the whole list, and the
/// Explore map's bell opens the latest few (`limit`) in a glass sheet with a
/// "See all" that pushes the whole list into the same stack. Rows, routing and
/// read-marking are shared, so the two cannot drift.
struct NotificationInboxView: View {
    /// Rows to show before "See all"; nil for the whole inbox.
    var limit: Int?

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            NotificationList(limit: limit, closeSheet: { dismiss() })
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Close", systemImage: "xmark") { dismiss() }
                    }
                }
        }
    }
}

/// The list itself, and where each row leads.
struct NotificationList: View {
    var limit: Int?
    /// Dismisses the sheet this lives in. A seed opens in the player, which
    /// sits under every sheet, so the sheet has to get out of the way first.
    var closeSheet: () -> Void

    @Environment(AppModel.self) private var model
    @State private var openPost: Activity?
    @State private var openProfile: UUID?
    @State private var showsAll = false
    /// Groups opened to show their members.
    @State private var expanded: Set<String> = []

    private var inbox: NotificationInbox { model.notifications }

    /// A burst from one person (or milestones landing together) is one line.
    private var groups: [NotificationGroup] { NotificationGroup.group(inbox.items) }

    private var shownGroups: [NotificationGroup] {
        let all = groups
        return limit.map { Array(all.prefix($0)) } ?? all
    }

    /// Every row behind what is on screen, for read-marking.
    private var shown: [MeadowNotification] { shownGroups.flatMap(\.members) }

    var body: some View {
        content
            .navigationTitle("Activity")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(item: $openPost) { PostDetailView(activity: $0) }
            .navigationDestination(item: $openProfile) { PublicProfileView(userID: $0) }
            #if DEBUG
            // `MEADOW_INBOX_PROFILE=1` with the `inbox` scene: opens the first
            // row's person, for checking the profile over the sheet's glass.
            .task {
                guard ProcessInfo.processInfo.environment["MEADOW_INBOX_PROFILE"] != nil else { return }
                for _ in 0..<20 where shown.isEmpty { try? await Task.sleep(for: .milliseconds(250)) }
                try? await Task.sleep(for: .seconds(1))
                openProfile = shown.lazy.compactMap { $0.actors.first?.id }.first
            }
            #endif
            .navigationDestination(isPresented: $showsAll) {
                NotificationList(limit: nil, closeSheet: closeSheet)
            }
            .toolbar {
                if inbox.unreadCount > 0 {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Mark all read", systemImage: "checkmark") {
                            Task { await inbox.markAllRead() }
                        }
                    }
                }
            }
            .refreshable { await inbox.refresh() }
            .task {
                if inbox.items.isEmpty || limit != nil { await inbox.refresh() }
                // Opening the inbox is the act of reading it. Only what is
                // actually on screen, though: a page never scrolled to has
                // not been seen, and "Mark all read" is the gesture for that.
                await inbox.markRead(shown)
            }
    }

    @ViewBuilder
    private var content: some View {
        if inbox.isLoadingFirstPage {
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let failure = inbox.failure, inbox.items.isEmpty {
            ContentUnavailableView("Couldn't load activity", systemImage: "bell.slash", description: Text(failure))
        } else if inbox.items.isEmpty {
            ContentUnavailableView(
                "Nothing yet",
                systemImage: "bell",
                description: Text("Likes, comments and pickups on what you plant show up here."))
        } else {
            List {
                ForEach(shownGroups) { group in
                    Button {
                        open(group)
                    } label: {
                        NotificationRowView(notification: group.lead,
                                            preview: preview(for: group),
                                            group: group,
                                            isExpanded: expanded.contains(group.id))
                    }
                    .buttonStyle(.plain)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                    // No rule between the title and the first row.
                    .listRowSeparator(group.id == shownGroups.first?.id ? .hidden : .automatic, edges: .top)
                    // Nor under the last one, unless "See all" follows it.
                    .listRowSeparator(group.id == shownGroups.last?.id && !showsSeeAll && !expanded.contains(group.id)
                                      ? .hidden : .automatic,
                                      edges: .bottom)
                    .onAppear {
                        if limit == nil, let last = group.members.last { inbox.loadMoreIfNeeded(currentItem: last) }
                    }

                    if group.isGrouped, expanded.contains(group.id) {
                        ForEach(group.members) { notification in
                            Button {
                                open(notification)
                            } label: {
                                NotificationRowView(notification: notification,
                                                    preview: inbox.subjects.preview(for: notification))
                                    .padding(.leading, 24)
                            }
                            .buttonStyle(.plain)
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                        }
                    }
                }

                if showsSeeAll {
                    Button {
                        showsAll = true
                    } label: {
                        HStack {
                            Text("See all activity")
                                .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .font(.subheadline.weight(.semibold))
                        // Starts where the row text does, not at the sheet edge.
                        .padding(.leading, NotificationRowView.textLeading)
                        .padding(.trailing, NotificationRowView.horizontalPadding)
                        .padding(.vertical, 14)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden, edges: .bottom)
                }

                if inbox.isLoadingMore, limit == nil {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                }
            }
            .listStyle(.plain)
            // Lets a glass sheet show through, and keeps the full-height sheet
            // on the system's own background.
            .scrollContentBackground(.hidden)
            .environment(\.defaultMinListRowHeight, 0)
            // Room above the home indicator, so the last line is not pinned to
            // the sheet's bottom edge.
            .contentMargins(.bottom, 24, for: .scrollContent)
        }
    }

    private var showsSeeAll: Bool {
        limit != nil && (groups.count > shownGroups.count || !inbox.reachedEnd)
    }

    /// A single row's preview; a group shows its newest member's picture and
    /// counts in place of a quote.
    private func preview(for group: NotificationGroup) -> NotificationPreview {
        var preview = inbox.subjects.preview(for: group.lead)
        if group.isGrouped { preview.quote = nil }
        return preview
    }

    /// A group opens to show what is in it; a single row opens its subject.
    private func open(_ group: NotificationGroup) {
        guard group.isGrouped else { return open(group.lead) }
        Task { await inbox.markRead(group.members) }
        if expanded.contains(group.id) { expanded.remove(group.id) } else { expanded.insert(group.id) }
    }

    /// A row is a way back to the thing it is about.
    private func open(_ notification: MeadowNotification) {
        Task { await inbox.markRead([notification]) }

        let post = notification.subject.wireID.flatMap { inbox.subjects.posts[$0] }
        switch NotificationDestination.of(notification, post: post) {
        case .post(let activity):
            openPost = activity
        case .seed(let id):
            closeSheet()
            if let seed = post?.seed, seed.id == id { model.open(seed) } else { model.openSeed(id) }
        case .profile(let id):
            openProfile = id
        case .resolvePost(let id):
            // The batch has not landed (or failed): fetch this one now.
            Task {
                if let activity = try? await model.backend.activities(ids: [id]).first {
                    openPost = activity
                } else {
                    model.toasts.show("That post is gone now.", symbol: "clock.badge.xmark")
                }
            }
        case nil:
            break
        }
    }
}
