import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

/// Writing a post.
///
/// Laid out the way the references do it, because this is a form people already
/// know: cancel and post at the top where the thumb expects them, the writing
/// surface immediately under your own face, and the attachment row pinned above
/// the keyboard rather than hidden behind a menu.
struct ComposePostView: View {
    /// Words that failed to send last time, offered again.
    var initial: PostActions.Draft?
    var onPublish: (PostActions.Draft) async throws -> Void

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var text = ""
    @State private var media: [PostMedia] = []
    @State private var attached: Seed?
    @State private var picking: [PhotosPickerItem] = []
    @State private var showSeedPicker = false
    @State private var isSending = false
    @State private var isAttaching = false
    @State private var failure: String?
    @FocusState private var writing: Bool

    private static let limit = 500
    private static let mediaLimit = 4

    private var trimmed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var canSend: Bool {
        (!trimmed.isEmpty || !media.isEmpty) && trimmed.count <= Self.limit && !isSending
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .top, spacing: 12) {
                        AvatarView(profile: model.me, size: 44)

                        // Vertical axis, so Return inserts a paragraph instead
                        // of submitting. A post that cannot hold two paragraphs
                        // is a status, not a post.
                        TextField("What did you find?", text: $text, axis: .vertical)
                            .font(.body)
                            .lineLimit(6...30)
                            .focused($writing)
                            .accessibilityIdentifier("compose.body")
                    }

                    if !media.isEmpty { mediaStrip }
                    if let attached { seedAttachment(attached) }

                    if let failure {
                        Label(failure, systemImage: "exclamationmark.circle")
                            .font(.footnote)
                            .foregroundStyle(.red)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(16)
            }
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom) { attachmentBar }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        Task { await send() }
                    } label: {
                        Text("Post")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(Meadow.onAccent)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 8)
                            .background(canSend ? Meadow.accent : Meadow.disabledFill, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(!canSend)
                }
            }
            .sheet(isPresented: $showSeedPicker) {
                SeedAttachmentPicker(seeds: model.plantedSeeds) { seed in
                    attached = seed
                    showSeedPicker = false
                }
            }
        }
        .onAppear {
            writing = true
            // Once, on open: a failed post comes back as it was written.
            if let initial, text.isEmpty, media.isEmpty, attached == nil {
                text = initial.text
                media = initial.media
                attached = initial.seed
            }
        }
    }

    // MARK: - Attachments

    private var attachmentBar: some View {
        HStack(spacing: 20) {
            PhotosPicker(selection: $picking,
                         maxSelectionCount: Self.mediaLimit,
                         matching: .any(of: [.images, .videos])) {
                Image(systemName: "photo.on.rectangle.angled")
            }
            .onChange(of: picking) { _, items in
                Task { await attach(items) }
            }

            Button { showSeedPicker = true } label: {
                Image(systemName: "leaf.fill")
            }
            .accessibilityLabel("Attach a seed")
            .disabled(model.plantedSeeds.isEmpty)

            if isAttaching { ProgressView().controlSize(.small) }

            Spacer(minLength: 0)

            Text("\(Self.limit - trimmed.count)")
                .font(.footnote.monospacedDigit())
                .foregroundStyle(trimmed.count > Self.limit ? .red : .secondary)
        }
        .font(.title3)
        .foregroundStyle(Meadow.accent)
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .background(.bar)
    }

    private var mediaStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(media) { item in
                    ArtworkView(url: ProfileMediaFiles.resolve(item.url) ?? item.url, size: 108, cornerRadius: 14)
                        .overlay(alignment: .topTrailing) {
                            Button {
                                media.removeAll { $0.id == item.id }
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(.white)
                                    .frame(width: 24, height: 24)
                                    .background(.black.opacity(0.6), in: Circle())
                            }
                            .buttonStyle(.plain)
                            .padding(6)
                            .accessibilityLabel("Remove attachment")
                        }
                        .overlay(alignment: .bottomLeading) { badge(item) }
                }
            }
        }
        .scrollClipDisabled()
    }

    @ViewBuilder
    private func badge(_ item: PostMedia) -> some View {
        if let badge = item.kind.badge {
            Group {
                if item.kind.isBadgeSymbol {
                    Image(systemName: badge)
                } else {
                    Text(badge)
                }
            }
            .font(.caption2.weight(.bold))
            .foregroundStyle(.white)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(.black.opacity(0.6), in: Capsule())
            .padding(6)
        }
    }

    private func seedAttachment(_ seed: Seed) -> some View {
        HStack(spacing: 10) {
            ArtworkView(url: seed.track.artworkURL, size: 44, cornerRadius: 8)
            VStack(alignment: .leading, spacing: 2) {
                Text(seed.track.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                Text(seed.track.artistName).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 0)
            Button { attached = nil } label: {
                Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Remove attached seed")
        }
        .padding(10)
        .background(Color(.secondarySystemBackground),
                    in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    // MARK: - Work

    @MainActor
    private func attach(_ items: [PhotosPickerItem]) async {
        guard !items.isEmpty else { return }
        isAttaching = true
        defer {
            isAttaching = false
            picking = []
        }
        for item in items.prefix(Self.mediaLimit - media.count) {
            do {
                let prepared = try await PostMediaImport.prepare(item)
                let me = model.backend.currentUserID

                // Poster first, so a failed video upload does not leave a row
                // pointing at a movie with nothing to draw while it loads.
                let posterURL = try await model.media.store(prepared.posterData, kind: .post, for: me)

                var videoURL: URL?
                if let videoData = prepared.videoData {
                    videoURL = try await model.media.storeVideo(videoData, for: me)
                }

                media.append(PostMedia(kind: prepared.kind,
                                       url: posterURL,
                                       aspectRatio: prepared.aspectRatio,
                                       videoURL: videoURL))
            } catch let error as PostMediaImport.Failure {
                // These say something actionable — too long, wrong format — so
                // they are worth more than "couldn't be added".
                failure = error.errorDescription
            } catch {
                failure = "That attachment couldn't be added."
            }
        }
    }

    private func send() async {
        guard canSend else { return }
        isSending = true
        failure = nil
        do {
            try await onPublish(PostActions.Draft(text: trimmed, media: media, seed: attached))
            dismiss()
        } catch {
            failure = error.localizedDescription
        }
        isSending = false
    }
}

private extension UTType {
    var conformsToVideo: Bool { conforms(to: .movie) }
}

/// Choosing which of your own seeds to attach.
private struct SeedAttachmentPicker: View {
    let seeds: [Seed]
    let onPick: (Seed) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(seeds) { seed in
                Button { onPick(seed) } label: { SeedRowView(seed: seed) }
                    .buttonStyle(.plain)
            }
            .listStyle(.plain)
            .navigationTitle("Attach a seed")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
