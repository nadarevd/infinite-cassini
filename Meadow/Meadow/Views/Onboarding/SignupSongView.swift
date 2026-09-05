import SwiftUI

/// One song, pinned to the profile.
///
/// This is where the record finally earns its place: a record for a record,
/// rather than a record standing in for a photograph. The chosen cover goes in
/// the label, which is what a label is for, and the preview plays as soon as it
/// lands — the step demonstrates the thing it is asking for.
struct SignupSongView: View {
    @Binding var track: MusicTrack?
    let onBack: () -> Void
    let onContinue: () -> Void

    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var query = ""
    @State private var results: [MusicTrack] = []
    @State private var isSearching = false
    @State private var searchTask: Task<Void, Never>?
    @State private var searchError: String?
    @FocusState private var searching: Bool

    var body: some View {
        OnboardingScaffold(
            step: .song,
            title: OnboardingStep.song.title,
            subtitle: OnboardingStep.song.subtitle,
            continueLabel: OnboardingStep.song.continueLabel,
            canContinue: track != nil,
            footnote: track == nil ? "Optional. You can pick one later from your profile." : nil,
            errorMessage: searchError,
            secondaryLabel: track == nil ? "Skip for now" : "Choose another",
            onSecondary: {
                if track == nil { onContinue() } else { clearChoice() }
            },
            onBack: { stop(); onBack() },
            onContinue: { stop(); onContinue() }
        ) {
            if let track {
                chosen(track)
            } else {
                search
            }
        }
        .onDisappear(perform: stop)
    }

    // MARK: - Chosen

    private func chosen(_ track: MusicTrack) -> some View {
        VStack(spacing: 18) {
            SignupRecord(isSpinning: model.player.isCurrent(track) && model.player.isPlaying) {
                SignupRecordCover(url: track.artworkURL)
            }
            .frame(maxWidth: 190)
            .shadow(color: .black.opacity(0.18), radius: 20, y: 12)

            VStack(spacing: 4) {
                Text(track.title)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Meadow.ink)
                    .multilineTextAlignment(.center)
                Text(track.artistName)
                    .font(.subheadline)
                    .foregroundStyle(Meadow.inkSecondary)
            }

            if track.previewURL != nil {
                Button {
                    model.player.toggle(track)
                } label: {
                    Label(model.player.isCurrent(track) && model.player.isPlaying
                          ? "Pause preview" : "Play preview",
                          systemImage: model.player.isCurrent(track) && model.player.isPlaying
                          ? "pause.fill" : "play.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Meadow.accent)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 11)
                        .background(Meadow.accent.opacity(0.14), in: Capsule())
                        .contentTransition(.symbolEffect(.replace))
                }
                .buttonStyle(.pressable)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Your song: \(track.title) by \(track.artistName)")
    }

    // MARK: - Search

    private var search: some View {
        VStack(alignment: .leading, spacing: 14) {
            // The same radar the permissions step uses, turning: records
            // orbiting you, which is the picture the whole app is selling.
            if results.isEmpty {
                SignupRadar(covers: SignupPermissionsView.nearbyCovers,
                            isOrbiting: true, diameter: 72)
                    .frame(maxWidth: .infinity)
                    .padding(.bottom, 4)
                    .transition(.opacity)
            }

            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").foregroundStyle(Meadow.inkSecondary)
                TextField("Song or artist", text: $query)
                    .focused($searching)
                    .submitLabel(.search)
                    .autocorrectionDisabled()
                    .accessibilityIdentifier("signup.songQuery")
                if isSearching { ProgressView().controlSize(.small) }
            }
            .font(.body)
            .foregroundStyle(Meadow.ink)
            .tint(Meadow.accent)
            .padding(.horizontal, 16)
            .padding(.vertical, 18)
            .background(Meadow.field, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16)
                .strokeBorder(searching ? Meadow.accent : Meadow.border,
                              lineWidth: searching ? 1.5 : 1))

            if results.isEmpty {
                Text(query.isEmpty
                     ? "The one you'd want a stranger to hear first."
                     : (isSearching ? "Searching…" : "Nothing for “\(query)”."))
                    .font(.footnote)
                    .foregroundStyle(Meadow.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                VStack(spacing: 0) {
                    ForEach(results) { result in
                        Button { choose(result) } label: { row(result) }
                            .buttonStyle(.pressable)
                        if result.id != results.last?.id {
                            Rectangle().fill(Meadow.border).frame(height: 1).padding(.leading, 64)
                        }
                    }
                }
            }
        }
        .onChange(of: query) { _, value in scheduleSearch(value) }
    }

    private func row(_ result: MusicTrack) -> some View {
        HStack(spacing: 12) {
            ArtworkView(url: result.artworkURL, size: 52, cornerRadius: 10)
            VStack(alignment: .leading, spacing: 2) {
                Text(result.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Meadow.ink)
                    .lineLimit(1)
                Text(result.artistName)
                    .font(.caption)
                    .foregroundStyle(Meadow.inkSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            Image(systemName: "plus.circle.fill")
                .font(.system(size: 22))
                .foregroundStyle(Meadow.accent)
        }
        .padding(.vertical, 10)
        .contentShape(.rect)
    }

    // MARK: - Actions

    /// Debounced, so typing a title does not fire a request per keystroke.
    private func scheduleSearch(_ value: String) {
        searchTask?.cancel()
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else {
            results = []
            isSearching = false
            return
        }
        isSearching = true
        searchTask = Task {
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            do {
                let found = try await model.catalog.search(trimmed, limit: 12)
                guard !Task.isCancelled else { return }
                results = found
                searchError = nil
            } catch {
                guard !Task.isCancelled else { return }
                results = []
                searchError = "Couldn't reach the catalog. Try again, or skip for now."
            }
            isSearching = false
        }
    }

    private func choose(_ result: MusicTrack) {
        searching = false
        withAnimation(reduceMotion ? nil : Meadow.Motion.enter(0.3)) { track = result }
        // The step is asking for a song; playing it is the whole demonstration.
        if result.previewURL != nil { model.player.play(result) }
    }

    private func clearChoice() {
        stop()
        withAnimation(reduceMotion ? nil : Meadow.Motion.enter(0.24)) { track = nil }
        results = []
        query = ""
    }

    private func stop() {
        searchTask?.cancel()
        if let track, model.player.isCurrent(track) { model.player.stop() }
    }
}
