import SwiftUI
import UIKit

/// Settings › Invite friends: "Bring a friend to the meadow" (Figma
/// `Meadow/Growth` S3, 511:146 dark / 511:341 light).
///
/// The card doubles as the share image, so a message looks like Meadow
/// rather than a bare link. The code is shown grouped, as people read it
/// aloud; it is copied and shared ungrouped, because that is what pastes.
struct InviteSheet: View {
    let code: String
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var colorScheme
    @State private var share: InviteShare?
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: Meadow.Space.l) {
            Text("Bring a friend to the meadow")
                .font(.title3.weight(.bold))
                .foregroundStyle(Meadow.ink)
                .padding(.top, Meadow.Space.xl)

            InviteCard(code: code, name: model.me?.displayName ?? "",
                       skin: model.me?.markerSkin ?? .matte, shape: model.me?.markerShape ?? .circle) {
                ArtworkView(url: model.me?.favoriteTrack?.artworkURL,
                            size: MarkerGeometry.artworkRect(model.me?.markerShape ?? .circle).width,
                            cornerRadius: 0)
            }

            VStack(spacing: Meadow.Space.xs) {
                MeadowButton(title: "Share invite") {
                    model.analytics.log(.inviteShared, ["method": .string("share")])
                    share = makeShare()
                }
                    .accessibilityIdentifier("invite.share")
                MeadowButton(title: copied ? "Copied" : "Copy code", style: .plain) { copy() }
                    .accessibilityIdentifier("invite.copy")
            }
            .padding(.top, Meadow.Space.s)
        }
        .padding(.horizontal, Meadow.Space.xl)
        .frame(maxHeight: .infinity, alignment: .top)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .sheet(item: $share) { share in
            ActivitySheet(items: share.items)
                .presentationDetents([.medium, .large])
                .ignoresSafeArea()
        }
    }

    private func copy() {
        model.analytics.log(.inviteShared, ["method": .string("copy")])
        UIPasteboard.general.string = code
        copied = true
        Task {
            try? await Task.sleep(for: .seconds(2))
            copied = false
        }
    }

    /// The card as a picture, drawn with a filled marker: the song's cover
    /// loads asynchronously and an `ImageRenderer` would catch it blank.
    @MainActor private func makeShare() -> InviteShare {
        let link = SignupAttribution.inviteLink(for: code)
        let text = "Come find songs on the map with me in Meadow. My invite code is \(code). \(link.absoluteString)"
        let card = InviteCard(code: code, name: model.me?.displayName ?? "",
                              skin: model.me?.markerSkin ?? .matte, shape: model.me?.markerShape ?? .circle) {
            Meadow.accent
        }
        .frame(width: 354)
        .environment(\.colorScheme, colorScheme)
        let renderer = ImageRenderer(content: card)
        renderer.scale = 3
        var items: [Any] = []
        if let image = renderer.uiImage { items.append(image) }
        items.append(text)
        return InviteShare(items: items)
    }
}

private struct InviteShare: Identifiable {
    let id = UUID()
    let items: [Any]
}

/// The system share sheet for several kinds of item at once: `ShareLink`
/// shares one type, and the invite is an image and a link together.
private struct ActivitySheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

/// The invite card: the person's marker on a hill, and their code.
struct InviteCard<Artwork: View>: View {
    let code: String
    let name: String
    let skin: MarkerSkin
    let shape: MarkerShape
    @ViewBuilder var artwork: () -> Artwork

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            MarkerView(skin: skin, shape: shape, state: MarkerState(), isSelected: false, artwork: artwork)
                .padding(.bottom, 40)
                .frame(maxWidth: .infinity, minHeight: 150, maxHeight: 150, alignment: .bottom)
                // The hill: a wide ellipse whose top shows over the card's
                // edge. A background, so its width never sizes the card.
                .background(alignment: .bottom) {
                    Ellipse()
                        .fill(Meadow.Invite.hill)
                        .frame(width: 560, height: 120)
                        .offset(y: 60)
                }
                .background(Meadow.Quest.hero)
                .clipped()
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: Meadow.Space.xs) {
                Text("Your invite code")
                    .textCase(.uppercase)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Meadow.inkSecondary)
                Text(verbatim: SignupAttribution.grouped(code))
                    .scaledFont(34, weight: .bold, relativeTo: .largeTitle)
                    .kerning(1)
                    .foregroundStyle(Meadow.ink)
                    .accessibilityLabel(code.map(String.init).joined(separator: " "))
                Text(verbatim: footnote)
                    .font(.caption)
                    .foregroundStyle(Meadow.inkSecondary)
            }
            .padding(Meadow.Space.l)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Meadow.Invite.ground)
        }
        .clipShape(.rect(cornerRadius: Meadow.cardRadius))
        .accessibilityElement(children: .combine)
    }

    private var footnote: String {
        let site = APIConfig.webURL.replacingOccurrences(of: "https://", with: "") + "/beta"
        return name.isEmpty ? site : "\(name) · \(site)"
    }
}
