import SwiftUI

/// The "…" on anything somebody else made.
///
/// One component rather than a menu per screen, because the obligation is
/// per *surface*: App Store Guideline 1.2 wants every piece of user content
/// reportable and every person blockable, and a menu that has to be re-typed
/// on each new screen is a menu that will be missing from the next one.
///
/// Attach it with `.moderatable(...)` and a screen gets the whole thing —
/// menu, report sheet, confirmation, and the toast — in one line.
struct ModerationMenu: View {
    var subject: ReportSubject
    var author: ActivityActor
    /// The post this menu sits on, when it is one. On your own post the menu
    /// offers Pin and Delete instead of Report, Mute and Block.
    var post: Activity?
    /// Called once the person is gone from this screen's data, so the list can
    /// drop the row instead of leaving a ghost that reappears on scroll.
    var onHidden: () -> Void = {}
    /// The "…" glyph for rows in a list, or a labelled row for places with room
    /// to say what it is, such as the player's Info popover.
    var appearance: Appearance = .ellipsis
    /// The "…" glyph's tap target. 30 where rows are tight; 44 where there is room.
    var hitSize: CGFloat = 30

    /// `glassCircle`: a full-strength "…" in a Liquid Glass circle `hitSize`
    /// across, to sit beside glass buttons (the profile header's Follow).
    enum Appearance { case ellipsis, row, glassCircle }

    @Environment(AppModel.self) private var model
    @State private var state = ModerationState()
    @State private var reporting = false
    @State private var confirmingBlock = false
    @State private var confirmingDelete = false

    /// Never offer to block yourself.
    private var isMe: Bool { author.id == model.me?.id }

    var body: some View {
        Menu {
            if !isMe {
                Button {
                    reporting = true
                } label: {
                    Label("Report \(subject.noun)", systemImage: "flag")
                }

                Button {
                    Task { await setMuted(!state.isMuted) }
                } label: {
                    Label(state.isMuted ? "Unmute \(author.handleFormatted)" : "Mute \(author.handleFormatted)",
                          systemImage: state.isMuted ? "speaker.wave.2" : "speaker.slash")
                }

                Button(role: .destructive) {
                    if state.isBlocked {
                        Task { await setBlocked(false) }
                    } else {
                        confirmingBlock = true
                    }
                } label: {
                    Label(state.isBlocked ? "Unblock \(author.handleFormatted)" : "Block \(author.handleFormatted)",
                          systemImage: state.isBlocked ? "person.crop.circle.badge.checkmark" : "hand.raised")
                }
            } else if let post, post.isOwnPostCandidate {
                Button {
                    model.posts.setPinned(!post.isPinned, post)
                } label: {
                    Label(post.isPinned ? "Unpin from profile" : "Pin to your profile",
                          systemImage: post.isPinned ? "pin.slash" : "pin")
                }
                if post.isDeletable {
                    // Only raises a flag: the dialog presents from this
                    // control once the menu has gone, never from another
                    // dialog's action.
                    Button(role: .destructive) {
                        confirmingDelete = true
                    } label: {
                        Label("Delete post", systemImage: "trash")
                    }
                }
            } else {
                // Your own content still gets a menu, so the button does not
                // appear and disappear down a list.
                Text("This is yours")
            }
        } label: {
            switch appearance {
            case .ellipsis:
                Image(systemName: "ellipsis")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: hitSize, height: hitSize)
                    .contentShape(.rect)
                    .accessibilityLabel("More options")
            case .glassCircle:
                Image(systemName: "ellipsis")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .frame(width: hitSize, height: hitSize)
                    .contentShape(.circle)
                    .glassEffect(.regular.interactive(), in: .circle)
                    .accessibilityLabel("More options")
            case .row:
                Label("Report or block", systemImage: "flag")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .contentShape(.rect)
            }
        }
        .buttonStyle(.plain)
        .task(id: author.id) {
            // Nothing to look up about yourself.
            guard !isMe else { return }
            state = (try? await model.backend.moderationState(for: author.id)) ?? ModerationState()
        }
        .sheet(isPresented: $reporting) {
            ReportSheet(subject: subject, author: author, onFiled: onHidden)
        }
        .confirmationDialog("Block \(author.handleFormatted)?",
                            isPresented: $confirmingBlock, titleVisibility: .visible) {
            Button("Block", role: .destructive) { Task { await setBlocked(true) } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("You won't see each other's posts, seeds or profiles, and any follow between you is removed. They aren't told, but they will notice.")
        }
        .confirmationDialog("Delete post?", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                if let post { model.posts.delete(post) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("It will be removed from your profile, the feed and search, "
                 + "along with its replies, likes and reposts. This can't be undone.")
        }
    }

    private func setBlocked(_ blocked: Bool) async {
        do {
            try await model.backend.setBlocked(blocked, userID: author.id)
            state.isBlocked = blocked
            model.toasts.show(blocked ? "Blocked \(author.handleFormatted)" : "Unblocked \(author.handleFormatted)",
                              symbol: blocked ? "hand.raised.fill" : "person.crop.circle.badge.checkmark")
            if blocked {
                model.hideSeeds(plantedBy: author.id)
                onHidden()
            } else {
                // Their seeds are allowed back; fetch rather than guess.
                await model.refreshNearby(force: true)
            }
        } catch {
            model.toasts.error("That didn't go through. Try again.")
        }
    }

    private func setMuted(_ muted: Bool) async {
        do {
            try await model.backend.setMuted(muted, userID: author.id)
            state.isMuted = muted
            // Says out loud that muting is private. People hesitate over these
            // buttons precisely because they cannot tell who finds out.
            model.toasts.show(muted ? "Muted \(author.handleFormatted) · they aren't told"
                                    : "Unmuted \(author.handleFormatted)",
                              symbol: muted ? "speaker.slash.fill" : "speaker.wave.2.fill")
            if muted {
                model.hideSeeds(plantedBy: author.id)
                onHidden()
            } else {
                await model.refreshNearby(force: true)
            }
        } catch {
            model.toasts.error("That didn't go through. Try again.")
        }
    }
}

/// Picks a reason and files the report.
struct ReportSheet: View {
    var subject: ReportSubject
    var author: ActivityActor
    var onFiled: () -> Void = {}

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var reason: ReportReason?
    @State private var detail = ""
    @State private var isSending = false
    @FocusState private var detailFocused: Bool

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(ReportReason.allCases) { option in
                        Button {
                            withAnimation(.snappy(duration: 0.18)) { reason = option }
                        } label: {
                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: option.symbol)
                                    .font(.body)
                                    .foregroundStyle(reason == option ? Meadow.accent : .secondary)
                                    .frame(width: 24)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(option.title)
                                        .font(.body)
                                        .foregroundStyle(.primary)
                                    Text(option.detail)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                Spacer(minLength: 0)
                                if reason == option {
                                    Image(systemName: "checkmark")
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(Meadow.accent)
                                }
                            }
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                    }
                } header: {
                    Text("Why are you reporting this \(subject.noun)?")
                }

                if reason != nil {
                    Section {
                        TextField("Anything else we should know?", text: $detail, axis: .vertical)
                            .lineLimit(3...6)
                            .focused($detailFocused)
                    } footer: {
                        Text("Optional. Reports are reviewed by a person.")
                    }
                }

                if reason?.offersSupport == true {
                    Section {
                        // The report matters less than the person reading this
                        // does. Shown before the send button, not after.
                        Link(destination: URL(string: "https://findahelpline.com")!) {
                            Label("Find a helpline near you", systemImage: "heart.circle")
                        }
                    } footer: {
                        Text("If somebody is in immediate danger, contact your local emergency number.")
                    }
                }
            }
            .navigationTitle("Report")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Send") { Task { await send() } }
                        .disabled(reason == nil || isSending)
                }
            }
        }
        .presentationDetents([.large])
    }

    private func send() async {
        guard let reason else { return }
        isSending = true
        defer { isSending = false }
        do {
            try await model.backend.report(subject, reason: reason,
                                           detail: detail.trimmingCharacters(in: .whitespacesAndNewlines))
            // The content goes immediately, before any human looks at it.
            // Waiting for a moderator to agree makes a report feel ignored,
            // and the person already said they did not want to see it.
            model.toasts.show("Reported · you won't see it again", symbol: "flag.fill")
            if case .seed(let seedID) = subject { model.hideSeed(seedID) }
            onFiled()
            dismiss()
        } catch {
            model.toasts.error("That report didn't send. Try again.")
        }
    }
}
