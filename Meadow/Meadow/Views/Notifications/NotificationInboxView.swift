import SwiftUI

/// Everything that has happened to you, newest first.
struct NotificationInboxView: View {
    @Environment(AppModel.self) private var model

    private var inbox: NotificationInbox { model.notifications }

    @State private var openProfile: UUID?

    var body: some View {
        NavigationStack {
            content
                .navigationDestination(item: $openProfile) { id in
                    PublicProfileView(userID: id)
                }
                .navigationTitle("Activity")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    if inbox.unreadCount > 0 {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Mark all read", systemImage: "checkmark.circle") {
                                Task { await inbox.markAllRead() }
                            }
                        }
                    }
                }
                .refreshable { await inbox.refresh() }
                .task {
                    await inbox.refresh()
                    // Opening the inbox is the act of reading it. Only what is
                    // actually on screen, though — a page never scrolled to
                    // has not been seen, and "Mark all read" is the gesture
                    // for deciding otherwise.
                    await inbox.markRead(inbox.items)
                }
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
                ForEach(inbox.items) { notification in
                    Button {
                        open(notification)
                    } label: {
                        NotificationRowView(notification: notification)
                    }
                    .buttonStyle(.plain)
                    .listRowBackground(notification.isRead ? Color.clear : Color.accentColor.opacity(0.06))
                    .onAppear { inbox.loadMoreIfNeeded(currentItem: notification) }
                }

                if inbox.isLoadingMore {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .listRowSeparator(.hidden)
                }
            }
            .listStyle(.plain)
        }
    }

    /// A row is a way back to the thing it is about. A follow has no object
    /// beyond the person, so it opens them.
    private func open(_ notification: MeadowNotification) {
        Task { await inbox.markRead([notification]) }

        if let seedID = notification.subject.seedID {
            model.openSeed(seedID)
        } else if notification.subject == .you, let actor = notification.actors.first {
            openProfile = actor.id
        }
    }
}
