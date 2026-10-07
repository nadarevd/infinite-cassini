import SwiftUI

/// The comment field floating at the bottom of the full panel, and its send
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

    static func == (lhs: Self, rhs: Self) -> Bool { lhs.target == rhs.target }

    @State private var draft = ""
    @State private var isSending = false
    @FocusState private var writing: Bool

    private var trimmed: String { draft.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// The field's glyphs and type, from Figma's control labels.
    private static let glyph = Color(red: 0xBF / 255, green: 0xBF / 255, blue: 0xBF / 255)
    private static let glyphSecondary = Color(red: 0x73 / 255, green: 0x73 / 255, blue: 0x73 / 255)

    var body: some View {
        HStack(spacing: 10) {
            field
            sendButton
        }
    }

    private var field: some View {
        HStack(spacing: 4) {
            // Both glyphs are the field's decoration in Figma, not controls;
            // dictation already lives on the keyboard.
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Self.glyph)
                .accessibilityHidden(true)
            TextField("Add a comment", text: $draft,
                      prompt: Text("Add a comment").foregroundStyle(Self.glyph),
                      axis: .vertical)
                .lineLimit(1...3)
                .focused($writing)
                .foregroundStyle(.white)
                .tint(.white)
            Image(systemName: "mic")
                .foregroundStyle(Self.glyphSecondary)
                .accessibilityHidden(true)
        }
        .font(.system(size: 13, weight: .medium))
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
        }
    }
}
