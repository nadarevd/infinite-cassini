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
    /// The post this one will carry inside it.
    var quoting: Activity? = nil
    var onPublish: (PostActions.Draft) async throws -> Void

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var text = ""
    @State private var attachments: ComposeAttachmentQueue?
    @State private var attached: Seed?
    @State private var picking: [PhotosPickerItem] = []
    @State private var showSeedPicker = false
    @State private var isSending = false
    @State private var failure: String?
    @FocusState private var writing: Bool

    private static let limit = 500
    private static let mediaLimit = 4

    private var trimmed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var list: ComposeAttachmentList { attachments?.list ?? ComposeAttachmentList() }
    private var canSend: Bool {
        (!trimmed.isEmpty || !list.isEmpty) && trimmed.count <= Self.limit && !isSending
            && list.isPostable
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
                        TextField(quoting == nil ? "What did you find?" : "Add your take", text: $text, axis: .vertical)
                            .font(.body)
                            .lineLimit(6...30)
                            .focused($writing)
                            .accessibilityIdentifier("compose.body")
                    }

                    if !list.isEmpty { mediaStrip }
                    if let attached { seedAttachment(attached) }
                    if let quoting { QuoteCard(quoted: .post(quoting)) }

                    if let attachmentNote {
                        Label(attachmentNote, systemImage: "exclamationmark.circle")
                            .font(.footnote)
                            .foregroundStyle(.red)
                            .fixedSize(horizontal: false, vertical: true)
                    }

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
            guard attachments == nil else { return }
            let queue = ComposeAttachmentQueue(store: { [model] in model.media },
                                               userID: { [model] in model.backend.currentUserID })
            attachments = queue
            // Once, on open: a failed post comes back as it was written.
            if let initial, text.isEmpty, attached == nil {
                text = initial.text
                queue.restore(initial.media)
                attached = initial.seed
            }
        }
        .onDisappear { attachments?.discard() }
    }

    // MARK: - Attachments

    private var attachmentBar: some View {
        HStack(spacing: 20) {
            // `.current` hands over the file as it is in the library. The
            // default, `.automatic`, transcodes HEVC to full-resolution H.264
            // before giving anything back, which for a 4K clip is a long wait
            // for a file that is compressed again to 720p straight after.
            PhotosPicker(selection: $picking,
                         maxSelectionCount: max(Self.mediaLimit - list.count, 1),
                         matching: .any(of: [.images, .videos]),
                         preferredItemEncoding: .current) {
                Image(systemName: "photo.on.rectangle.angled")
            }
            .disabled(list.count >= Self.mediaLimit)
            .onChange(of: picking) { _, items in
                guard !items.isEmpty else { return }
                attachments?.add(Array(items.prefix(Self.mediaLimit - list.count)))
                picking = []
            }

            Button { showSeedPicker = true } label: {
                Image(systemName: "leaf.fill")
            }
            .accessibilityLabel("Attach a seed")
            .disabled(model.plantedSeeds.isEmpty)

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
                ForEach(list.items) { item in
                    AttachmentTile(item: item,
                                   onRemove: { attachments?.remove(item.id) },
                                   onRetry: { attachments?.retry(item.id) })
                }
            }
        }
        .scrollClipDisabled()
    }

    /// Why Post is greyed out, or what went wrong, in words.
    private var attachmentNote: String? {
        for item in list.items {
            if case .failed(let message, _) = item.phase { return message }
        }
        return nil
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

    private func send() async {
        guard canSend else { return }
        isSending = true
        failure = nil
        do {
            try await onPublish(PostActions.Draft(text: trimmed, media: list.media, seed: attached,
                                                  quoting: quoting))
            dismiss()
        } catch {
            failure = error.localizedDescription
        }
        isSending = false
    }
}

/// One attachment in the composer: the picture, a bar while it uploads, an
/// X to take it back, and Retry when it failed.
private struct AttachmentTile: View {
    let item: ComposeAttachment
    let onRemove: () -> Void
    let onRetry: () -> Void

    private static let side: CGFloat = 108

    var body: some View {
        picture
            .frame(width: Self.side, height: Self.side)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay { if item.isFailed { failedOverlay } }
            .overlay(alignment: .bottom) { progressBar }
            .overlay(alignment: .bottomLeading) { badge }
            .overlay(alignment: .topTrailing) { removeButton }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(accessibilityText)
    }

    @ViewBuilder
    private var picture: some View {
        if let poster = item.poster {
            Image(uiImage: poster).resizable().scaledToFill()
        } else if let media = item.media {
            ArtworkView(url: ProfileMediaFiles.resolve(media.url) ?? media.url,
                        size: Self.side, cornerRadius: 14)
        } else {
            ZStack {
                Color(.secondarySystemBackground)
                if !item.isFailed { ProgressView() }
            }
        }
    }

    @ViewBuilder
    private var progressBar: some View {
        if item.isBusy {
            Group {
                if let progress = item.progress {
                    ProgressView(value: progress)
                } else {
                    ProgressView(value: 0).opacity(0.4)
                }
            }
            .progressViewStyle(.linear)
            .tint(.white)
            .padding(.horizontal, 10)
            .padding(.bottom, 8)
            .shadow(color: .black.opacity(0.4), radius: 2)
        }
    }

    @ViewBuilder
    private var badge: some View {
        if item.kind == .video, !item.isFailed {
            HStack(spacing: 3) {
                Image(systemName: "play.fill")
                if let duration = item.duration {
                    Text(ComposeAttachment.durationText(duration)).monospacedDigit()
                }
            }
            .font(.caption2.weight(.bold))
            .foregroundStyle(.white)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(.black.opacity(0.6), in: Capsule())
            .padding(6)
            .padding(.bottom, item.isBusy ? 12 : 0)
        }
    }

    private var failedOverlay: some View {
        ZStack {
            Color.black.opacity(0.55)
            VStack(spacing: 6) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.title3)
                if case .failed(_, let canRetry) = item.phase, canRetry {
                    Button("Retry", action: onRetry)
                        .font(.caption.weight(.bold))
                        .buttonStyle(.borderedProminent)
                        .controlSize(.mini)
                        .accessibilityIdentifier("compose.attachment.retry")
                } else {
                    Text("Can't add").font(.caption.weight(.semibold))
                }
            }
            .foregroundStyle(.white)
        }
    }

    private var removeButton: some View {
        Button(action: onRemove) {
            Image(systemName: "xmark")
                .font(.caption2.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 24, height: 24)
                .background(.black.opacity(0.6), in: Circle())
        }
        .buttonStyle(.plain)
        .padding(6)
        .accessibilityLabel(item.isBusy ? "Cancel and remove attachment" : "Remove attachment")
    }

    private var accessibilityText: String {
        let what = item.kind == .video ? "Video" : "Photo"
        switch item.phase {
        case .ready: return what
        case .failed(let message, _): return "\(what), failed. \(message)"
        default:
            if let progress = item.progress {
                return "\(what), uploading, \(Int(progress * 100)) percent"
            }
            return "\(what), preparing"
        }
    }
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
