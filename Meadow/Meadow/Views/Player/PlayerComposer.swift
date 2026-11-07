import SwiftUI

/// The comment field floating at the bottom of the page, and its send
/// button.
///
/// It floats over the comments rather than sitting under them. Replying is
/// the reason the panel is open at this size, so the field never scrolls out
/// of reach, and the comments stay visible running underneath it.
///
/// Equatable on `target`, what `send` posts to, rather than on `send` itself,
/// which is a new closure every time the panel above it is re-evaluated.
struct PlayerComposer: View, Equatable {
    /// What the comments go to: the seed's or the song's id. A new target
    /// is a new `send`.
    var target: AnyHashable
    /// Posts the text. Returns whether it went, so the draft is only cleared
    /// once there is somewhere else it lives.
    var send: (String) async -> Bool
    /// The field's placeholder. A seed with a note asks for a reply to it.
    var prompt: String = "Add a comment"
    /// A reply in progress to one comment (MEAD-002). Observed directly, so
    /// it is left out of `==`.
    var replying: CommentReplyDraft? = nil

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.target == rhs.target && lhs.prompt == rhs.prompt && lhs.replying === rhs.replying
    }

    /// The comment being answered, if a Reply was tapped.
    private var answering: SeedComment? {
        if case .comment(let parent) = replying?.target { return parent }
        return nil
    }

    private var placeholder: String {
        answering.map { "Reply to @\($0.authorHandle)" } ?? prompt
    }

    @State private var draft = ""
    @State private var isSending = false
    @FocusState private var writing: Bool

    private var trimmed: String { draft.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// The field's glyphs and type, from Figma's control labels.
    private static let glyph = Color(red: 0xBF / 255, green: 0xBF / 255, blue: 0xBF / 255)
    private static let glyphSecondary = Color(red: 0x73 / 255, green: 0x73 / 255, blue: 0x73 / 255)

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let answering {
                replyChip(answering)
            }
            HStack(spacing: 10) {
                field
                sendButton
            }
        }
        .onChange(of: answering?.id) { _, id in
            if id != nil { writing = true }
        }
    }

    private func replyChip(_ parent: SeedComment) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "arrowshape.turn.up.left")
                .accessibilityHidden(true)
            Text("Replying to @\(parent.authorHandle)")
                .lineLimit(1)
            Button {
                replying?.target = nil
            } label: {
                Image(systemName: "xmark.circle.fill")
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Cancel reply")
        }
        .scaledFont(12, weight: .medium)
        .foregroundStyle(.white.opacity(0.8))
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .glassEffect(.regular, in: .capsule)
    }

    private var field: some View {
        HStack(spacing: 4) {
            // Both glyphs are the field's decoration in Figma, not controls;
            // dictation already lives on the keyboard.
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Self.glyph)
                .accessibilityHidden(true)
            TextField(placeholder, text: $draft,
                      prompt: Text(placeholder).foregroundStyle(Self.glyph),
                      axis: .vertical)
                .lineLimit(1...3)
                .focused($writing)
                .foregroundStyle(.white)
                .tint(.white)
            Image(systemName: "mic")
                .foregroundStyle(Self.glyphSecondary)
                .accessibilityHidden(true)
        }
        .scaledFont(13, weight: .medium)
        .padding(.leading, 11)
        .padding(.trailing, 10)
        .padding(.vertical, 8)
        .frame(minHeight: 46)
        .glassEffect(.regular, in: .rect(cornerRadius: 23))
        .contentShape(.rect(cornerRadius: 23))
        .onTapGesture { writing = true }
    }

    private var sendButton: some View {
        Button {
            Task { await submit() }
        } label: {
            ZStack {
                if isSending {
                    ProgressView().controlSize(.small).tint(.white)
                } else {
                    Image(.arrowUpSharp)
                        .resizable()
                        .frame(width: 18, height: 18)
                }
            }
            .foregroundStyle(.white)
            .frame(width: 46, height: 46)
            .background(PlayerChip.fill, in: .circle)
            .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .disabled(isSending || trimmed.isEmpty)
        .opacity(trimmed.isEmpty ? 0.5 : 1)
        .accessibilityLabel("Send comment")
    }

    private func submit() async {
        let text = trimmed
        guard !text.isEmpty, !isSending else { return }
        isSending = true
        defer { isSending = false }
        if await send(text) {
            draft = ""
            writing = false
            replying?.target = nil
        }
    }
}

/// The reply the page's comment field is writing, shared between the thread's
/// Reply buttons and the field.
@MainActor @Observable
final class CommentReplyDraft {
    var target: CommentReply?
}

/// What the page's comment field and empty thread say. A planter's note leads
/// the thread, so for anyone but the planter the field is a reply to it, and
/// posts as one: the planter is notified as "replied to you" (058).
enum SeedReplyPrompt {
    static let comment = "Add a comment"
    static let replyToNote = "Reply to the note"

    /// The planter commenting on their own seed is not replying to themselves.
    static func composer(seed: Seed, viewer: UUID?) -> String {
        hasNote(seed) && viewer != seed.planterID ? replyToNote : comment
    }

    /// What a comment from the field answers: the comment whose Reply was
    /// tapped, else the note for anyone but the planter, else nothing.
    static func reply(seed: Seed, viewer: UUID?, answering: CommentReply?) -> CommentReply? {
        if let answering { return answering }
        guard hasNote(seed), let planter = seed.planterID, viewer != planter else { return nil }
        return .note(planter: planter)
    }

    static func hasNote(_ seed: Seed) -> Bool {
        seed.message?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
    }
}
