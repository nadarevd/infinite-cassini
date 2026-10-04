import SwiftUI
import PhotosUI

/// Edit identity, photos and the seed marker skin.
///
/// Avatar icons and banner gradients are gone — uploads cover both, so the only
/// cosmetic left is the marker skin (premium ones show a lock).
struct EditProfileSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var displayName = ""
    @State private var handle = ""
    @State private var availability: HandleAvailability?
    @State private var bio = ""
    @State private var website = ""
    @State private var location = ""
    @State private var markerSkin: MarkerSkin = .classic
    @State private var favoriteTrack: MusicTrack?
    @State private var showPaywall = false
    /// `onAppear` fires again on the way back from any pushed screen. Without
    /// this, returning from the song picker reloaded the saved profile over
    /// the song just chosen, and over any other unsaved edit with it.
    @State private var hasLoaded = false

    // Photo uploads. `pendingUploads` tracks files written during this editing
    // session so the ones that don't make it into the saved profile get swept
    // up instead of lingering in the container.
    @State private var avatarURL: URL?
    @State private var bannerURL: URL?
    @State private var avatarItem: PhotosPickerItem?
    @State private var bannerItem: PhotosPickerItem?
    @State private var pendingUploads: [URL] = []
    @State private var isImporting = false
    @State private var cropCandidate: CropCandidate?

    /// A picked photo waiting to be framed.
    private struct CropCandidate: Identifiable {
        let id = UUID()
        let image: UIImage
        let kind: ProfileMediaKind
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Identity") {
                    TextField("Display name", text: $displayName)
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 2) {
                            Text("@").foregroundStyle(.secondary)
                            TextField("handle", text: $handle)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .onChange(of: handle) { _, newValue in
                                    handle = SignupIdentity.normalizedHandle(newValue)
                                    availability?.check(handle)
                                }
                        }
                        // Checked here, so a collision is a sentence rather
                        // than a Postgres constraint name at save time.
                        HandleStatusLabel(state: availability?.state ?? .empty, handle: handle)
                    }
                    TextField("Bio", text: $bio, axis: .vertical)
                        .lineLimit(2...4)
                }

                Section("About") {
                    ProfileLinksFields(website: $website, location: $location)
                }

                Section {
                    photoRow(hasPhoto: avatarURL != nil,
                             selection: $avatarItem,
                             onRemove: { avatarURL = nil }) {
                        AvatarView(profile: previewProfile, size: 60)
                    }
                } header: {
                    Text("Profile photo")
                } footer: {
                    Text("Without a photo you get the Meadow mark.")
                }

                Section {
                    if let favoriteTrack {
                        HStack(spacing: 12) {
                            ArtworkView(url: favoriteTrack.artworkURL, size: 48, cornerRadius: 8)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(favoriteTrack.title)
                                    .font(.subheadline.weight(.semibold))
                                    .lineLimit(1)
                                Text(favoriteTrack.artistName)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.vertical, 4)
                    }

                    NavigationLink {
                        FavoriteTrackPicker(track: $favoriteTrack)
                    } label: {
                        Label(favoriteTrack == nil ? "Choose a song" : "Change song",
                              systemImage: "music.note")
                            .font(.subheadline.weight(.semibold))
                    }

                    if favoriteTrack != nil {
                        Button("Remove song", role: .destructive) { favoriteTrack = nil }
                            .font(.subheadline)
                    }
                } header: {
                    Text("On repeat")
                }

                Section("Banner") {
                    photoRow(hasPhoto: bannerURL != nil,
                             selection: $bannerItem,
                             onRemove: { bannerURL = nil }) {
                        bannerPreview
                    }
                }

                Section {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            // Paid skins are left out of the row entirely.
                            // They were selectable, locked and sold here, and
                            // nothing in the app renders them on a map yet, so
                            // in the beta they are neither shown nor promised.
                            ForEach(MarkerSkin.allCases.filter { BetaMode.showsPaidFeatures || !$0.requiresPremium }) { skin in
                                cosmeticSwatch(
                                    isSelected: markerSkin == skin,
                                    isLocked: skin.requiresPremium && !model.isPremium,
                                    label: skin.displayName) {
                                        Circle()
                                            .stroke(skin.ringColor, lineWidth: 4)
                                            .padding(10)
                                    } onTap: {
                                        if skin.requiresPremium && !model.isPremium {
                                            model.presentPaywall(.cosmetic(skin.displayName))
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
                    Text("How your planted seeds look on everyone's map.")
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Edit Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") {
                        let orphans = pendingUploads
                        dismiss()
                        Task { await discard(orphans) }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", systemImage: "checkmark") {
                        Task {
                            await save()
                            dismiss()
                        }
                    }
                    .disabled(displayName.isEmpty || handle.isEmpty
                              || !(availability?.state ?? .empty).allowsSubmit
                              || !ProfileLinks.website(website).canSave)
                }
            }
            .onAppear {
                guard !hasLoaded, let me = model.me else { return }
                hasLoaded = true
                displayName = me.displayName
                handle = me.handle
                // Seeded with the handle already owned, which is always free
                // to its owner — otherwise saving without touching the handle
                // would report it as taken.
                let checker = HandleAvailability(backend: model.backend, currentHandle: me.handle)
                availability = checker
                // Checked immediately, not only on edit. Without this the
                // state stays `.empty`, `.empty` refuses to submit, and Save
                // is disabled from the moment the sheet opens — for somebody
                // who has changed nothing about their handle at all.
                checker.check(me.handle)
                bio = me.bio
                website = me.website?.absoluteString ?? ""
                location = me.location ?? ""
                avatarURL = me.avatarURL
                bannerURL = me.bannerURL
                markerSkin = me.markerSkin
                favoriteTrack = me.favoriteTrack
            }
            .onChange(of: avatarItem) { _, item in
                guard let item else { return }
                avatarItem = nil
                Task { await importPhoto(item, kind: .avatar) }
            }
            .onChange(of: bannerItem) { _, item in
                guard let item else { return }
                bannerItem = nil
                Task { await importPhoto(item, kind: .banner) }
            }
            .sheet(isPresented: $showPaywall) {
                PaywallView()
            }
            .fullScreenCover(item: $cropCandidate) { candidate in
                ImageCropperView(
                    image: candidate.image,
                    aspectRatio: candidate.kind == .avatar ? 1 : Theme.bannerAspectRatio,
                    title: candidate.kind == .avatar ? "Move and Scale" : "Position Banner",
                    isCircular: candidate.kind == .avatar,
                    onCancel: { cropCandidate = nil },
                    onConfirm: { cropped in
                        let kind = candidate.kind
                        cropCandidate = nil
                        Task { await store(cropped, kind: kind) }
                    })
            }
        }
    }

    // MARK: - Photo picking

    /// The profile as it would look with the unsaved edits applied, so the
    /// pickers preview what you are actually choosing.
    private var previewProfile: UserProfile? {
        guard var me = model.me else { return nil }
        me.displayName = displayName
        me.avatarURL = avatarURL
        me.bannerURL = bannerURL
        return me
    }

    private var bannerPreview: some View {
        Group {
            if let photo = ProfileMediaFiles.resolve(bannerURL) {
                AsyncImage(url: photo) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    Theme.profilePlaceholder
                }
            } else {
                Theme.profilePlaceholder
            }
        }
        .frame(width: 96, height: 48)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private func photoRow<Preview: View>(
        hasPhoto: Bool,
        selection: Binding<PhotosPickerItem?>,
        onRemove: @escaping () -> Void,
        @ViewBuilder preview: () -> Preview
    ) -> some View {
        HStack(spacing: 14) {
            preview()

            VStack(alignment: .leading, spacing: 8) {
                PhotosPicker(selection: selection, matching: .images, photoLibrary: .shared()) {
                    Label(hasPhoto ? "Change photo" : "Choose photo",
                          systemImage: "photo.on.rectangle.angled")
                        .font(.subheadline.weight(.semibold))
                }
                if hasPhoto {
                    Button("Remove photo", role: .destructive, action: onRemove)
                        .font(.caption)
                }
            }

            Spacer()

            if isImporting { ProgressView() }
        }
        .disabled(isImporting)
        .padding(.vertical, 4)
    }

    private func importPhoto(_ item: PhotosPickerItem, kind: ProfileMediaKind) async {
        isImporting = true
        defer { isImporting = false }

        do {
            guard let data = try await item.loadTransferable(type: Data.self),
                  let image = UIImage(data: data) else {
                throw ProfileMediaError.unreadableImage
            }
            cropCandidate = CropCandidate(image: image.normalizedUpright(), kind: kind)
        } catch {
            model.toasts.error(error.localizedDescription)
        }
    }

    private func store(_ cropped: UIImage, kind: ProfileMediaKind) async {
        guard let userID = model.me?.id,
              let data = cropped.jpegData(compressionQuality: 0.95) else {
            model.toasts.error(ProfileMediaError.unreadableImage.localizedDescription)
            return
        }
        do {
            let url = try await model.media.store(data, kind: kind, for: userID)
            pendingUploads.append(url)
            switch kind {
            case .avatar: avatarURL = url
            case .banner: bannerURL = url
            // Post media never reaches this sheet; it is stored from the
            // composer and belongs to an activity, not to a profile.
            case .post: break
            }
        } catch {
            model.toasts.error(error.localizedDescription)
        }
    }

    private func discard(_ urls: [URL]) async {
        for url in urls { await model.media.remove(url) }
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
        let replaced = [me.avatarURL, me.bannerURL].compactMap { $0 }

        me.displayName = displayName
        me.handle = handle
        me.bio = bio
        me.website = ProfileLinks.website(website).url
        me.location = ProfileLinks.location(location)
        me.avatarURL = avatarURL
        me.bannerURL = bannerURL
        me.markerSkin = markerSkin
        me.favoriteTrack = favoriteTrack
        await model.updateProfile(me)

        // Sweep up session uploads that lost out, plus photos this save replaced.
        let kept = Set([avatarURL, bannerURL].compactMap { $0?.lastPathComponent })
        await discard((pendingUploads + replaced).filter { !kept.contains($0.lastPathComponent) })
    }
}
