import SwiftUI

/// One song, pinned to the profile.
///
/// This is the plant-a-song search, not a lookalike of it: the same search
/// field, the same shelves before anything is typed, the same top result and
/// rows with their preview buttons. Somebody learns how to find a song once,
/// here, and it works the same way the first time they plant one. It used to
/// be a separate, simpler search that ranked differently and had no previews,
/// which taught the wrong thing a step before the real thing.
///
/// It searches the catalog chosen on the step before, through the same
/// `SongSearchModel` planting builds — the account's catalog is not set until
/// the account exists, so it is built from the choice directly.
struct SignupSongView: View {
    @Binding var track: MusicTrack?
    let provider: MusicProviderKind
    let onBack: () -> Void
    let onContinue: () -> Void

    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var search: SongSearchModel?
    @FocusState private var isSearchFocused: Bool

    var body: some View {
        OnboardingScaffold(
            step: .song,
            title: OnboardingStep.song.title,
            subtitle: OnboardingStep.song.subtitle,
            // Nothing to confirm until something is chosen; the way on before
            // that is the quiet skip, not a disabled button promising more.
            continueLabel: track == nil ? nil : OnboardingStep.song.continueLabel,
            secondaryLabel: track == nil ? "Skip for now" : nil,
            onSecondary: { stop(); onContinue() },
            scrolls: false,
            onBack: { stop(); onBack() },
            onContinue: { stop(); onContinue() }
        ) {
            VStack(spacing: 0) {
                // A plain stack above the content, never an inset of it: the
                // content swaps views as the phase changes, and a field hosted
                // by a view that swaps loses focus on every keystroke.
                if track == nil, let search {
                    SearchField(
                        prompt: "Song, artist or album",
                        text: Bindable(search).query,
                        isFocused: $isSearchFocused,
                        onSubmit: search.retry)
                        .accessibilityIdentifier("signup.songQuery")
                        .padding(.horizontal, Meadow.margin)
                        .padding(.bottom, Meadow.Space.xs)
                        .transition(.opacity)
                }

                if let search {
                    SongSearchContent(search: search, onSelect: choose) {
                        if let track { chosen(track) }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                } else {
                    Spacer()
                }
            }
            .scrollDismissesKeyboard(.interactively)
            // A short result list never scrolls, so never sees the swipe.
            .scrollBounceBehavior(.always)
            .environment(\.listInset, Meadow.margin)
        }
        .task(id: provider) { await start() }
        .onDisappear(perform: stop)
    }

    // MARK: - Chosen

    /// The pick, pinned above the shelves so a second thought is one tap on a
    /// cover below it rather than a trip back into search.
    private func chosen(_ track: MusicTrack) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeader(title: "Your song")

            HStack(spacing: Meadow.Space.m) {
                ArtworkView(url: track.artworkURL, size: 76, cornerRadius: 12)
                VStack(alignment: .leading, spacing: 2) {
                    Text(track.title)
                        .font(.headline)
                        .foregroundStyle(Meadow.ink)
                    Text(track.artistName)
                        .font(.subheadline)
                        .foregroundStyle(Meadow.inkSecondary)
                    if let genre = track.genre {
                        Text(genre)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(Meadow.inkSecondary)
                            .padding(.horizontal, Meadow.Space.s)
                            .padding(.vertical, 3)
                            .background(Color(.tertiarySystemFill), in: Capsule())
                            .padding(.top, Meadow.Space.xs)
                    }
                }
                .lineLimit(1)
                Spacer(minLength: 0)
                PreviewButton(track: track, diameter: 44)
            }
            .padding(Meadow.Space.m)
            .background(Meadow.raised, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(Meadow.fieldBorder, lineWidth: 1))
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Your song: \(track.title) by \(track.artistName)")
            .accessibilityIdentifier("signup.chosenSong")
            .padding(.horizontal, Meadow.margin)

            Button("Choose another", action: chooseAnother)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Meadow.accent)
                .frame(minHeight: 44)
                .padding(.horizontal, Meadow.margin)
                .padding(.top, Meadow.Space.xs)
                .accessibilityIdentifier("signup.chooseAnother")
        }
        .transition(.opacity)
    }

    // MARK: - Actions

    private func start() async {
        let search = SongSearchModel(
            catalog: MusicCatalogFactory.catalog(for: provider),
            ranking: SongRanking(genrePriorities: model.settings.genrePriorities))
        self.search = search
        await search.loadShelves()
    }

    private func choose(_ result: MusicTrack) {
        isSearchFocused = false
        withAnimation(reduceMotion ? nil : Meadow.Motion.enter(0.3)) {
            track = result
            // Back to the shelves, with the pick pinned on top of them.
            search?.clear()
        }
        // The step is asking for a song; playing it is the whole demonstration.
        if result.previewURL != nil { model.player.play(result) }
    }

    private func chooseAnother() {
        stop()
        withAnimation(reduceMotion ? nil : Meadow.Motion.enter(0.24)) { track = nil }
        isSearchFocused = true
    }

    private func stop() {
        if let track, model.player.isCurrent(track) { model.player.stop() }
    }
}
