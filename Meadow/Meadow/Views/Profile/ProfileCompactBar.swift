import SwiftUI

/// The bar a profile collapses into once its name scrolls away, after X: the
/// banner, blurred, behind the navigation row; the person's name and post
/// count beside the back button; and a search over their posts.
///
/// It fills exactly the strip the activity tabs pin beneath, so the two read
/// as one header. Shared by your own profile and other people's.
struct ProfileCompactBar: ViewModifier {
    var profile: UserProfile?
    var postCount: Int?
    /// True once the profile's name row has scrolled under the bar.
    var isCollapsed: Bool
    /// Status bar plus navigation row, as `ProfileScroll.pinnedTop` measures it.
    var height: CGFloat
    var onSearch: () -> Void

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .top) {
                backdrop
                    .frame(height: height)
                    .opacity(isCollapsed ? 1 : 0)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                    // `height` is measured from the top of the screen, so the
                    // backdrop starts there too, under the status bar.
                    .ignoresSafeArea(edges: .top)
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    title
                        .opacity(isCollapsed ? 1 : 0)
                        .accessibilityHidden(!isCollapsed)
                }
                .sharedBackgroundVisibility(.hidden)

                ToolbarItem(placement: .topBarTrailing) {
                    Button("Search posts", systemImage: "magnifyingglass", action: onSearch)
                }
            }
            .animation(Meadow.Motion.enter(0.2), value: isCollapsed)
    }

    @ViewBuilder
    private var backdrop: some View {
        ZStack {
            if let photo = ProfileMediaFiles.resolve(profile?.bannerURL) {
                AsyncImage(url: photo) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    Theme.profilePlaceholder
                }
            } else {
                Theme.profilePlaceholder
            }
        }
        .blur(radius: 18, opaque: true)
        // Darkened so the white name reads over any banner, light or dark.
        .overlay(Color.black.opacity(0.35))
        .clipped()
    }

    @ViewBuilder
    private var title: some View {
        if let profile {
            VStack(alignment: .leading, spacing: 0) {
                Text(profile.displayName)
                    .font(.headline.weight(.bold))
                if let postCount {
                    Text("\(postCount.compactCount) \(postCount == 1 ? "post" : "posts")")
                        .font(.footnote)
                        .opacity(0.85)
                }
            }
            .foregroundStyle(.white)
            .lineLimit(1)
            // The toolbar offers a leading item very little width; the title
            // keeps its own instead of truncating to an initial.
            .fixedSize()
        }
    }
}

extension View {
    func profileCompactBar(profile: UserProfile?, postCount: Int?, isCollapsed: Bool,
                           height: CGFloat, onSearch: @escaping () -> Void) -> some View {
        modifier(ProfileCompactBar(profile: profile, postCount: postCount, isCollapsed: isCollapsed,
                                   height: height, onSearch: onSearch))
    }
}

extension UserProfile {
    /// This person as the feed refers to them, for a search scoped to them.
    var asActor: ActivityActor {
        ActivityActor(id: id, displayName: displayName, handle: handle, avatarURL: avatarURL)
    }
}
