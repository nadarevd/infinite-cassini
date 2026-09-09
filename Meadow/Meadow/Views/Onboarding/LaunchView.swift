import SwiftUI

/// What the app shows while it works out who you are.
///
/// Deliberately close to the static launch screen it replaces, so the handover
/// is invisible: same ground, same mark, same position. A different-looking
/// loading screen would trade one flash for another.
///
/// The spinner is delayed rather than immediate. A restore that finishes in
/// 200ms should look like the app opening, not like the app pausing — an
/// indicator that appears and vanishes inside a quarter-second reads as a
/// glitch, and shows up on exactly the fast connections that need it least.
struct LaunchView: View {
    @State private var showsProgress = false

    var body: some View {
        ZStack {
            Meadow.paper
                .ignoresSafeArea()

            VStack(spacing: 28) {
                MeadowMark(height: 46)

                ProgressView()
                    .controlSize(.regular)
                    .tint(Meadow.inkSecondary)
                    .opacity(showsProgress ? 1 : 0)
                    .animation(.easeIn(duration: 0.25), value: showsProgress)
            }
        }
        .task {
            try? await Task.sleep(for: .milliseconds(600))
            showsProgress = true
        }
        // The mark is the whole content, and it is decorative; what a screen
        // reader needs here is the state, once.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Opening Meadow")
    }
}
