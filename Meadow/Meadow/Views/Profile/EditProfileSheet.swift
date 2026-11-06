import SwiftUI
import PhotosUI

/// Edit profile (Figma `Profile / Edit`, 776:419): a live preview of your
/// header, then photo and banner, name, About and On Repeat. Cosmetics live in
/// Settings › Cosmetics.
struct EditProfileSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var displayName = ""
    @State private var handle = ""
    @State private var availability: HandleAvailability?
    @State private var bio = ""
    @State private var website = ""
    @State private var location = ""
    @State private var favoriteTrack: MusicTrack?
    /// `onAppear` fires again on the way back from any pushed screen. Without
    /// this, returning from the song picker reloaded the saved profile over
    /// the song just chosen, and over any other unsaved edit with it.
    @State private var hasLoaded = false

    // Photo uploads. `pendingUploads` tracks files written during this editing
    // session so the ones that don't make it into the saved profile get swept
    // up instead of lingering in the container.
    @State private var avatarURL: URL?
    @State private var bannerURL: URL?
    @State private var pendingUploads: [URL] = []
    @State private var isImporting = false
    @State private var cropCandidate: CropCandidate?

    /// A picked photo waiting to be framed.
    private struct CropCandidate: Identifiable {
        let id = UUID()
        let image: UIImage
        let kind: ProfileMediaKind
    }

    /// Which picture the options dialog and the photo picker are for.
    @State private var photoTarget: ProfileMediaKind?
    @State private var showPhotoOptions = false
    @State private var showLibrary = false
    @State private var libraryItem: PhotosPickerItem?
    @State private var showSongPicker = false
    /// Largest text: the preview collapses to name and handle until asked.
    @State private var showsFullPreview = false
    @Environment(\.dynamicTypeSize) private var typeSize

    private enum Field { case name, handle, bio, website, location }
    @FocusState private var focus: Field?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    previewStage
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                } header: {
                    Text("Preview")
                } footer: {
                    Text("Updates as you type. This is what people see on your profile.")
                }

                Section {
                    mediaRow(kind: .avatar, title: "Profile photo", detail: "Square, shown as a circle") {
                        AvatarView(profile: previewProfile, size: 44)
                    }
                    mediaRow(kind: .banner, title: "Banner", detail: "Wide, 2 by 1") {
                        bannerImage
                            .frame(width: 72, height: 44)
                            .clipShape(.rect(cornerRadius: 8, style: .continuous))
                    }
                } header: {
                    Text("Photo and banner")
                } footer: {
                    Text("Photos are cropped before upload. Without a photo you get the Meadow mark.")
                }

                Section("Name") {
                    field("Display name") {
                        TextField("Display name", text: $displayName)
                            .textContentType(.name)
                            .focused($focus, equals: .name)
                    }
                    field("Handle") {
                        HStack(spacing: 2) {
                            Text("@").foregroundStyle(.secondary)
                            TextField("handle", text: $handle)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .focused($focus, equals: .handle)
                                .onChange(of: handle) { _, newValue in
                                    handle = SignupIdentity.normalizedHandle(newValue)
                                    availability?.check(handle)
                                }
                        }
                        // Checked here, so a collision is a sentence rather
                        // than a Postgres constraint name at save time.
                        HandleStatusLabel(state: availability?.state ?? .empty, handle: handle)
                            .padding(.top, 2)
                    }
                }

                Section {
                    field("Bio") {
                        TextField("A line about you", text: $bio, axis: .vertical)
                            .lineLimit(2...6)
                            .focused($focus, equals: .bio)
                    }
                    field("Website") {
                        TextField(text: $website) { Text(verbatim: "example.com") }
                            .keyboardType(.URL)
                            .textContentType(.URL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .focused($focus, equals: .website)
                        if case .invalid(let reason) = ProfileLinks.website(website), focus != .website {
                            Label(reason, systemImage: "exclamationmark.circle")
                                .font(.footnote)
                                .foregroundStyle(Meadow.statusError)
                        }
                    }
                    field("Location") {
                        TextField(text: $location) { Text(verbatim: "Toronto") }
                            .textContentType(.addressCity)
                            .focused($focus, equals: .location)
                            .onChange(of: location) { _, newValue in
                                if newValue.count > ProfileLinks.locationMaxLength {
                                    location = String(newValue.prefix(ProfileLinks.locationMaxLength))
                                }
                            }
                    }
                } header: {
                    Text("About")
                } footer: {
                    Text("Links open in Safari. Location is a place name you type, never your GPS position.")
                }

                Section {
                    if let favoriteTrack {
                        HStack(spacing: 12) {
                            ArtworkView(url: favoriteTrack.artworkURL, size: 52, cornerRadius: 10)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(favoriteTrack.title)
                                    .font(.body.weight(.semibold))
                                Text(favoriteTrack.artistName)
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                            .lineLimit(2)
                            Spacer(minLength: 0)
                        }
                        .padding(.vertical, 2)
                        .accessibilityElement(children: .combine)
                        HStack {
                            Button("Change song") { showSongPicker = true }
                                .foregroundStyle(Meadow.settingsTile)
                            Spacer()
                            Button("Remove", role: .destructive) { self.favoriteTrack = nil }
                                .foregroundStyle(Meadow.statusError)
                        }
                        .buttonStyle(.borderless)
                    } else {
                        Button("Choose a song") { showSongPicker = true }
                            .foregroundStyle(Meadow.settingsTile)
                    }
                } header: {
                    Text("On Repeat")
                } footer: {
                    Text("One song pinned to the top of your profile. Anyone can play a preview.")
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Edit profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        let orphans = pendingUploads
                        dismiss()
                        Task { await discard(orphans) }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        Task {
                            await save()
                            dismiss()
                        }
                    }
                    .fontWeight(.semibold)
                    .tint(Meadow.settingsTile)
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
                // to its owner; otherwise saving without touching the handle
                // would report it as taken.
                let checker = HandleAvailability(backend: model.backend, currentHandle: me.handle)
                availability = checker
                // Checked at once, not only on edit: `.empty` refuses to
                // submit, which would disable Save for somebody who has
                // changed nothing about their handle at all.
                checker.check(me.handle)
                bio = me.bio
                website = me.website?.absoluteString ?? ""
                location = me.location ?? ""
                avatarURL = me.avatarURL
                bannerURL = me.bannerURL
                favoriteTrack = me.favoriteTrack
                #if DEBUG
                openDebugScreen()
                #endif
            }
            .confirmationDialog(photoTarget == .banner ? "Banner" : "Profile photo",
                                isPresented: $showPhotoOptions, titleVisibility: .visible) {
                Button("Choose from Photos") { showLibrary = true }
                if hasPhoto(photoTarget) {
                    Button("Remove Photo", role: .destructive) { removePhoto(photoTarget) }
                }
                Button("Cancel", role: .cancel) {}
            }
            .photosPicker(isPresented: $showLibrary, selection: $libraryItem, matching: .images,
                          photoLibrary: .shared())
            .onChange(of: libraryItem) { _, item in
                guard let item, let kind = photoTarget else { return }
                libraryItem = nil
                Task { await importPhoto(item, kind: kind) }
            }
            .sheet(isPresented: $showSongPicker) {
                FavoriteTrackPicker(track: $favoriteTrack)
            }
            .fullScreenCover(item: $cropCandidate) { candidate in
                ImageCropperView(
                    image: candidate.image,
                    aspectRatio: candidate.kind == .avatar ? 1 : Theme.bannerAspectRatio,
                    title: candidate.kind == .avatar ? "Move and scale" : "Banner",
                    isCircular: candidate.kind == .avatar,
                    previewProfile: candidate.kind == .banner ? previewProfile : nil,
                    onCancel: { cropCandidate = nil },
                    onConfirm: { cropped in
                        let kind = candidate.kind
                        cropCandidate = nil
                        Task { await store(cropped, kind: kind) }
                    })
            }
        }
    }

    // MARK: - Preview

    /// The header as others will see it, with the edit chips on the banner
    /// and the photo, so the preview is also the way in (Figma 776:429).
    private var previewStage: some View {
        let profile = previewProfile
        let collapsed = typeSize.isAccessibilitySize && !showsFullPreview
        return VStack(alignment: .leading, spacing: 0) {
            if collapsed {
                VStack(alignment: .leading, spacing: 4) {
                    Text(displayName).font(.title3.bold())
                    Text("@\(handle)").font(.subheadline).foregroundStyle(.secondary)
                    Button("Show preview") { showsFullPreview = true }
                        .foregroundStyle(Meadow.link)
                        .padding(.top, 4)
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                ZStack(alignment: .bottomLeading) {
                    Color.clear
                        .aspectRatio(Theme.bannerAspectRatio, contentMode: .fit)
                        .overlay { bannerImage }
                        .clipped()
                        .accessibilityHidden(true)
                    AvatarView(profile: profile, size: 84)
                        .overlay(Circle().stroke(Color(.secondarySystemGroupedBackground), lineWidth: 4))
                        .accessibilityHidden(true)
                        .overlay(alignment: .bottomTrailing) {
                            Button { openPhotoOptions(.avatar) } label: {
                                SettingsIcon.camera.image
                                    .resizable().scaledToFit()
                                    .frame(width: 16, height: 16)
                                    .foregroundStyle(.white)
                                    .frame(width: 32, height: 32)
                                    .background(Meadow.settingsTile, in: .circle)
                                    .overlay(Circle().stroke(Color(.secondarySystemGroupedBackground), lineWidth: 3))
                            }
                            .buttonStyle(.plain)
                            .offset(x: 6, y: 4)
                            .accessibilityLabel("Edit photo")
                            .accessibilitySortPriority(1)
                        }
                        .padding(.leading, 18)
                        .offset(y: 42)
                }
                .overlay(alignment: .topTrailing) {
                    Button { openPhotoOptions(.banner) } label: {
                        HStack(spacing: 6) {
                            SettingsIcon.image.image
                                .resizable().scaledToFit()
                                .frame(width: 16, height: 16)
                            Text("Edit banner").font(.subheadline.weight(.semibold))
                        }
                        .foregroundStyle(Meadow.ink)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Color(.secondarySystemGroupedBackground), in: .capsule)
                    }
                    .buttonStyle(.plain)
                    .padding(12)
                    .accessibilitySortPriority(2)
                }
                .zIndex(1)

                VStack(alignment: .leading, spacing: 8) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(displayName.isEmpty ? " " : displayName).font(.title3.bold())
                        Text("@\(handle)").font(.subheadline).foregroundStyle(.secondary)
                    }
                    if !bio.isEmpty {
                        Text(bio).font(.subheadline)
                    }
                    if let profile { ProfileMetaRow(profile: profile).allowsHitTesting(false) }
                    if let favoriteTrack { onRepeatRow(favoriteTrack) }
                }
                .padding(.horizontal, 18)
                .padding(.top, 52)
                .padding(.bottom, 18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(previewLabel)
                .accessibilitySortPriority(3)
            }
        }
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(.rect(cornerRadius: 26, style: .continuous))
        .accessibilityElement(children: .contain)
        .animation(.easeInOut(duration: 0.2), value: showsFullPreview)
    }

    private var previewLabel: String {
        var parts = ["Profile preview", displayName, "at \(handle)"]
        if !bio.isEmpty { parts.append(bio) }
        if let favoriteTrack { parts.append("On Repeat, \(favoriteTrack.title) by \(favoriteTrack.artistName)") }
        return parts.joined(separator: ", ")
    }

    private func onRepeatRow(_ track: MusicTrack) -> some View {
        HStack(spacing: 10) {
            ArtworkView(url: track.artworkURL, size: 40, cornerRadius: 8)
            VStack(alignment: .leading, spacing: 0) {
                Text("ON REPEAT").font(.footnote).foregroundStyle(.secondary)
                Text("\(track.title) · \(track.artistName)")
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            SettingsIcon.play.image
                .resizable().scaledToFit()
                .frame(width: 22, height: 22)
                .foregroundStyle(Meadow.settingsTile)
        }
        .padding(.leading, 8)
        .padding(.trailing, 12)
        .padding(.vertical, 8)
        .background(Color(.tertiarySystemFill), in: .rect(cornerRadius: 16, style: .continuous))
    }

    // MARK: - Rows

    /// Label over value, as iOS Contacts edits a field.
    private func field<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            content()
                .accessibilityLabel(label)
        }
        .padding(.vertical, 2)
    }

    /// "Profile photo / Square, shown as a circle / Change".
    private func mediaRow<Thumb: View>(kind: ProfileMediaKind, title: String, detail: String,
                                       @ViewBuilder thumb: () -> Thumb) -> some View {
        Button { openPhotoOptions(kind) } label: {
            HStack(spacing: 12) {
                thumb()
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).foregroundStyle(Meadow.ink)
                    Text(detail).font(.footnote).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if isImporting && photoTarget == kind {
                    ProgressView()
                } else {
                    Text("Change").foregroundStyle(Meadow.settingsTile)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(isImporting)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title), \(detail)")
        .accessibilityHint("Change")
        .accessibilityAddTraits(.isButton)
    }

    @ViewBuilder private var bannerImage: some View {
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

    private func openPhotoOptions(_ kind: ProfileMediaKind) {
        photoTarget = kind
        // Nothing to remove: straight to the library.
        if hasPhoto(kind) { showPhotoOptions = true } else { showLibrary = true }
    }

    private func hasPhoto(_ kind: ProfileMediaKind?) -> Bool {
        switch kind {
        case .avatar: avatarURL != nil
        case .banner: bannerURL != nil
        default: false
        }
    }

    private func removePhoto(_ kind: ProfileMediaKind?) {
        switch kind {
        case .avatar: avatarURL = nil
        case .banner: bannerURL = nil
        default: break
        }
    }

    #if DEBUG
    /// `MEADOW_SCREEN=settings-edit-photo|banner|song` opens that step.
    private func openDebugScreen() {
        switch AppModel.debugScreen {
        case "settings-edit-photo": photoTarget = .avatar; showPhotoOptions = true
        case "settings-edit-song": showSongPicker = true
        case "settings-edit-crop", "settings-edit-cropbanner":
            let kind: ProfileMediaKind = AppModel.debugScreen == "settings-edit-crop" ? .avatar : .banner
            let size = CGSize(width: 1200, height: 800)
            let image = UIGraphicsImageRenderer(size: size).image { context in
                UIColor(red: 0.04, green: 0.12, blue: 0.08, alpha: 1).setFill()
                context.fill(CGRect(origin: .zero, size: size))
                UIColor(red: 0.16, green: 0.45, blue: 0.30, alpha: 1).setFill()
                context.cgContext.fillEllipse(in: CGRect(x: -300, y: 420, width: 1800, height: 900))
                UIColor(red: 0.26, green: 0.78, blue: 0.48, alpha: 1).setFill()
                context.cgContext.fillEllipse(in: CGRect(x: -200, y: 560, width: 1600, height: 800))
                UIColor(red: 0.93, green: 0.90, blue: 0.80, alpha: 1).setFill()
                context.cgContext.fillEllipse(in: CGRect(x: 920, y: 160, width: 160, height: 160))
            }
            cropCandidate = CropCandidate(image: image, kind: kind)
        default: break
        }
    }
    #endif

    // MARK: - Photo picking

    /// The profile as it would look with the unsaved edits applied, so the
    /// pickers preview what you are actually choosing.
    private var previewProfile: UserProfile? {
        guard var me = model.me else { return nil }
        me.displayName = displayName
        me.handle = handle
        me.bio = bio
        me.website = ProfileLinks.website(website).url
        me.location = ProfileLinks.location(location)
        me.avatarURL = avatarURL
        me.bannerURL = bannerURL
        me.favoriteTrack = favoriteTrack
        return me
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
              let data = cropped.strippedJPEG(quality: 0.95) else {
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
        me.favoriteTrack = favoriteTrack
        await model.updateProfile(me)

        // Sweep up session uploads that lost out, plus photos this save replaced.
        let kept = Set([avatarURL, bannerURL].compactMap { $0?.lastPathComponent })
        await discard((pendingUploads + replaced).filter { !kept.contains($0.lastPathComponent) })
    }
}
