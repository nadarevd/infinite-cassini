import SwiftUI

/// An `ActivityActor`'s face, or their initials when there is no photo.
///
/// `AvatarView` takes a `UserProfile`, which an actor deliberately is not — an
/// actor is the denormalised sliver a list row needs, and fetching a whole
/// profile per row to reuse one view is the N+1 the actor type exists to
/// prevent.
struct ActorAvatarView: View {
    let actor: ActivityActor
    var size: CGFloat = 38

    var body: some View {
        ZStack {
            if let photo = ProfileMediaFiles.resolve(actor.avatarURL) {
                AsyncImage(url: photo) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    initials
                }
            } else {
                initials
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        // The face is decoration beside a sentence that already names the
        // person; announcing it again makes every row read their name twice.
        .accessibilityHidden(true)
    }

    private var initials: some View {
        Circle()
            .fill(Color(.secondarySystemBackground))
            .overlay {
                Text(actor.initials)
                    .font(.system(size: size * 0.4, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
    }
}
