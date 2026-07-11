import SwiftUI

/// First-run experience: what Meadow is, who you are, and permissions.
struct WelcomeView: View {
    @Environment(AppModel.self) private var model

    @State private var page = 0
    @State private var displayName = ""
    @State private var handle = ""

    var body: some View {
        ZStack {
            BannerStyle.meadow.gradient
                .opacity(0.25)
                .ignoresSafeArea()

            switch page {
            case 0: hero
            case 1: howItWorks
            default: identity
            }
        }
        .animation(.easeInOut, value: page)
    }

    // MARK: - Page 0: hero

    private var hero: some View {
        VStack(spacing: 18) {
            Spacer()
            Image(systemName: "leaf.fill")
                .font(.system(size: 72))
                .foregroundStyle(Color.accentColor)
                .shadow(color: Color.accentColor.opacity(0.5), radius: 24)
            Text("Meadow")
                .font(.system(size: 44, weight: .bold, design: .rounded))
            Text("Music discovery, planted in the real world.")
                .font(.title3)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
            Spacer()
            Button {
                page = 1
            } label: {
                Text("Start wandering")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.glassProminent)
            .controlSize(.large)
            .padding(.horizontal, 32)
            .padding(.bottom, 40)
        }
    }

    // MARK: - Page 1: how it works

    private var howItWorks: some View {
        VStack(spacing: 24) {
            Spacer()
            Text("How it works")
                .font(.largeTitle.bold())

            VStack(alignment: .leading, spacing: 22) {
                explainRow("leaf.circle.fill", "Plant seeds",
                           "Drop a song at your exact spot — a note to whoever walks by next.")
                explainRow("map.circle.fill", "Discover nearby",
                           "Seeds appear on your map within \(Int(GameRules.discoveryRadius))m. Walk up close to collect them.")
                explainRow("person.2.circle.fill", "Meet the planters",
                           "Like, comment, follow. Every song comes from a real person, not an algorithm.")
            }
            .padding(.horizontal, 32)

            Spacer()
            Button {
                page = 2
                model.location.requestPermission()
            } label: {
                Text("Continue")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.glassProminent)
            .controlSize(.large)
            .padding(.horizontal, 32)
            .padding(.bottom, 40)
        }
    }

    private func explainRow(_ symbol: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: symbol)
                .font(.title)
                .foregroundStyle(Color.accentColor)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - Page 2: identity

    private var identity: some View {
        VStack(spacing: 20) {
            Spacer()
            AvatarView(profile: model.me, size: 80)
            Text("Who's planting?")
                .font(.title.bold())

            VStack(spacing: 12) {
                TextField("Display name", text: $displayName)
                    .textFieldStyle(.plain)
                    .padding(14)
                    .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                HStack(spacing: 2) {
                    Text("@").foregroundStyle(.secondary)
                    TextField("handle", text: $handle)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .onChange(of: handle) { _, newValue in
                            handle = String(newValue.lowercased()
                                .filter { $0.isLetter || $0.isNumber || $0 == "_" }
                                .prefix(20))
                        }
                }
                .padding(14)
                .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .padding(.horizontal, 32)

            Text("Your profile is public on every seed you plant. You can customize it anytime.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 48)

            Spacer()
            Button {
                Task { await finish() }
            } label: {
                Text("Plant your first steps 🌱")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.glassProminent)
            .controlSize(.large)
            .disabled(displayName.trimmingCharacters(in: .whitespaces).isEmpty || handle.isEmpty)
            .padding(.horizontal, 32)
            .padding(.bottom, 40)
        }
    }

    private func finish() async {
        if var me = try? await model.backend.currentProfile() {
            me.displayName = displayName.trimmingCharacters(in: .whitespaces)
            me.handle = handle
            await model.updateProfile(me)
        }
        model.settings.hasOnboarded = true
        await model.reloadProfile()
    }
}
