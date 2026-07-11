import SwiftUI

/// Edit identity + cosmetics. Premium cosmetics show a lock for free users
/// (the storefront/earning system is a stub for now — tapping a locked item
/// points at Meadow+).
struct EditProfileSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var displayName = ""
    @State private var handle = ""
    @State private var bio = ""
    @State private var avatarSymbol = "person.fill"
    @State private var bannerStyle: BannerStyle = .meadow
    @State private var markerSkin: MarkerSkin = .classic
    @State private var showPaywall = false

    private let avatarChoices = [
        "person.fill", "headphones", "music.quarternote.3", "opticaldisc",
        "guitars.fill", "pianokeys", "music.mic", "sun.max.fill",
        "moon.stars.fill", "bolt.fill", "flame.fill", "bird.fill",
        "tortoise.fill", "hare.fill", "pawprint.fill", "leaf.fill",
    ]

    var body: some View {
        NavigationStack {
            Form {
                Section("Identity") {
                    TextField("Display name", text: $displayName)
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
                    TextField("Bio", text: $bio, axis: .vertical)
                        .lineLimit(2...4)
                }

                Section("Avatar") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 12) {
                        ForEach(avatarChoices, id: \.self) { symbol in
                            Button {
                                avatarSymbol = symbol
                            } label: {
                                Image(systemName: symbol)
                                    .font(.title3)
                                    .frame(width: 44, height: 44)
                                    .background(
                                        avatarSymbol == symbol
                                            ? Color.accentColor.opacity(0.25)
                                            : Color(.secondarySystemBackground),
                                        in: Circle())
                                    .overlay(Circle().stroke(
                                        avatarSymbol == symbol ? Color.accentColor : .clear, lineWidth: 2))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("Banner") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(BannerStyle.allCases) { style in
                                cosmeticSwatch(
                                    isSelected: bannerStyle == style,
                                    isLocked: style.requiresPremium && !model.settings.isPremium,
                                    label: style.displayName) {
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .fill(style.gradient)
                                    } onTap: {
                                        if style.requiresPremium && !model.settings.isPremium {
                                            showPaywall = true
                                        } else {
                                            bannerStyle = style
                                        }
                                    }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }

                Section {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(MarkerSkin.allCases) { skin in
                                cosmeticSwatch(
                                    isSelected: markerSkin == skin,
                                    isLocked: skin.requiresPremium && !model.settings.isPremium,
                                    label: skin.displayName) {
                                        Circle()
                                            .stroke(skin.ringColor, lineWidth: 4)
                                            .padding(10)
                                    } onTap: {
                                        if skin.requiresPremium && !model.settings.isPremium {
                                            showPaywall = true
                                        } else {
                                            markerSkin = skin
                                        }
                                    }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                } header: {
                    Text("Seed marker skin")
                } footer: {
                    Text("How your planted seeds look on everyone's map. More cosmetics to earn and buy soon.")
                }
            }
            .navigationTitle("Edit Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", systemImage: "checkmark") {
                        Task {
                            await save()
                            dismiss()
                        }
                    }
                    .disabled(displayName.isEmpty || handle.isEmpty)
                }
            }
            .onAppear {
                guard let me = model.me else { return }
                displayName = me.displayName
                handle = me.handle
                bio = me.bio
                avatarSymbol = me.avatarSymbol
                bannerStyle = me.bannerStyle
                markerSkin = me.markerSkin
            }
            .sheet(isPresented: $showPaywall) {
                PaywallView()
            }
        }
    }

    private func cosmeticSwatch<Content: View>(
        isSelected: Bool, isLocked: Bool, label: String,
        @ViewBuilder content: () -> Content, onTap: @escaping () -> Void
    ) -> some View {
        Button(action: onTap) {
            VStack(spacing: 6) {
                content()
                    .frame(width: 64, height: 44)
                    .overlay {
                        if isLocked {
                            ZStack {
                                Color.black.opacity(0.4)
                                Image(systemName: "lock.fill")
                                    .font(.caption)
                                    .foregroundStyle(.white)
                            }
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                    }
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(isSelected ? Color.accentColor : .clear, lineWidth: 2.5))
                Text(label)
                    .font(.caption2)
                    .foregroundStyle(isSelected ? Color.accentColor : .secondary)
            }
        }
        .buttonStyle(.plain)
    }

    private func save() async {
        guard var me = model.me else { return }
        me.displayName = displayName
        me.handle = handle
        me.bio = bio
        me.avatarSymbol = avatarSymbol
        me.bannerStyle = bannerStyle
        me.markerSkin = markerSkin
        await model.updateProfile(me)
    }
}
