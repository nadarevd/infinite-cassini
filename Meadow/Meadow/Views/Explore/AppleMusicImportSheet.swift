import SwiftUI

/// Import collected seeds into an Apple Music playlist.
///
/// Configures exactly one action, deliberately: pick a destination playlist and
/// a collection window, and the unique tracks go in. Needs Meadow+ and an
/// Apple Music subscription.
struct AppleMusicImportSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    enum Window: String, CaseIterable, Identifiable {
        case week, month, quarter, all

        var id: String { rawValue }

        var label: String {
            switch self {
            case .week:    return "Last 7 days"
            case .month:   return "Last 30 days"
            case .quarter: return "Last 90 days"
            case .all:     return "All time"
            }
        }

        var days: Int? {
            switch self {
            case .week:    return 7
            case .month:   return 30
            case .quarter: return 90
            case .all:     return nil
            }
        }
    }

    @State private var window: Window = .month
    @State private var playlistName = Self.defaultPlaylistName
    @State private var useExisting = false
    @State private var playlists: [AppleMusicPlaylistExporter.PlaylistSummary] = []
    @State private var selectedPlaylistID: String?
    @State private var isLoadingPlaylists = false
    @State private var isImporting = false
    @State private var playlistError: String?
    /// Set after an export to a playlist not yet offered a cover: the sheet
    /// stays up to show the cover card instead of closing.
    @State private var coverOffer: CoverOffer?

    /// The default name for a new export playlist, in the "My Meadow" family.
    nonisolated static let defaultPlaylistName = "Meadow Collected Seeds"

    /// Unique tracks collected inside the window — the exact payload the
    /// import will send, so the count in the button is never a guess.
    private var tracks: [MusicTrack] {
        let cutoff = window.days.map { Date.now.addingTimeInterval(-Double($0) * 86400) }
        var seen = Set<String>()
        return model.collectedSeeds
            .filter { seed in
                guard let cutoff else { return true }
                return (seed.collectedAt ?? seed.createdAt) >= cutoff
            }
            .sorted { ($0.collectedAt ?? $0.createdAt) > ($1.collectedAt ?? $1.createdAt) }
            .compactMap { seed in
                // De-dupe on the provider's own id, not the title.
                seen.insert(seed.track.providerTrackID).inserted ? seed.track : nil
            }
    }

    private var isEntitled: Bool { model.isPremium }

    var body: some View {
        NavigationStack {
            Form {
                if let coverOffer {
                    Section {
                        CoverOfferCard(title: coverOffer.title) {
                            Task { await model.saveMyMeadowCover(title: coverOffer.title) }
                        } dismiss: {
                            dismiss()
                        }
                        .listRowInsets(EdgeInsets())
                    } header: {
                        Text("Added to “\(coverOffer.title)”")
                    }
                }
                if !isEntitled { premiumGate }

                Section {
                    Picker("Collected", selection: $window) {
                        ForEach(Window.allCases) { option in
                            Text(option.label).tag(option)
                        }
                    }
                } header: {
                    Text("Timeframe")
                } footer: {
                    Text(tracks.isEmpty
                         ? "No unique seeds collected in this window yet."
                         : "\(tracks.count) unique \(tracks.count == 1 ? "song" : "songs") ready to import.")
                }

                Section("Destination") {
                    Picker("Playlist", selection: $useExisting) {
                        Text("New playlist").tag(false)
                        Text("Existing playlist").tag(true)
                    }
                    .pickerStyle(.segmented)

                    if useExisting {
                        existingPicker
                    } else {
                        TextField("Playlist name", text: $playlistName)
                    }
                }

                Section {
                    Button {
                        Task { await runImport() }
                    } label: {
                        HStack {
                            if isImporting {
                                ProgressView().controlSize(.small)
                            } else {
                                Image(systemName: "arrow.down.circle.fill")
                            }
                            Text(isImporting ? "Importing…" : "Import \(tracks.count) to Apple Music")
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .disabled(!canImport)
                } footer: {
                    Text("Seeds are matched in the Apple Music catalog by track ID. Anything unavailable in your region is skipped.")
                }
            }
            .navigationTitle("Apple Music")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                }
            }
            .task {
                await model.loadGarden()
            }
            .onChange(of: useExisting) { _, wantsExisting in
                if wantsExisting, playlists.isEmpty { Task { await loadPlaylists() } }
            }
        }
    }

    private var canImport: Bool {
        guard isEntitled, !isImporting, !tracks.isEmpty else { return false }
        if useExisting { return selectedPlaylistID != nil }
        return !playlistName.trimmingCharacters(in: .whitespaces).isEmpty
    }

    private var premiumGate: some View {
        MeadowUpsell(
            style: .row,
            title: "Playlist import is a Meadow+ perk",
            message: "Set it up now, then upgrade to run it.",
            actionLabel: "Upgrade"
        ) {
            // Present after this sheet is gone: never one sheet from another.
            dismiss()
            Task {
                try? await Task.sleep(for: .seconds(0.4))
                model.presentPaywall(.playlistImport)
            }
        }
    }


    @ViewBuilder
    private var existingPicker: some View {
        if isLoadingPlaylists {
            HStack { ProgressView().controlSize(.small); Text("Reading your library…").foregroundStyle(.secondary) }
        } else if let playlistError {
            VStack(alignment: .leading, spacing: 6) {
                Text(playlistError)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button("Try again") { Task { await loadPlaylists() } }
                    .font(.caption.weight(.semibold))
            }
        } else if playlists.isEmpty {
            Text("No editable playlists found.")
                .foregroundStyle(.secondary)
        } else {
            Picker("Playlist", selection: $selectedPlaylistID) {
                Text("Choose…").tag(String?.none)
                ForEach(playlists) { playlist in
                    Text(playlist.name).tag(Optional(playlist.id))
                }
            }
        }
    }

    private func loadPlaylists() async {
        isLoadingPlaylists = true
        playlistError = nil
        defer { isLoadingPlaylists = false }
        do {
            playlists = try await AppleMusicPlaylistExporter.libraryPlaylists()
        } catch {
            playlistError = error.localizedDescription
        }
    }

    private func runImport() async {
        guard model.requirePremium(.playlistImport) else { return }
        isImporting = true
        defer { isImporting = false }

        let destination: AppleMusicPlaylistExporter.Destination
        if useExisting, let id = selectedPlaylistID,
           let playlist = playlists.first(where: { $0.id == id }) {
            destination = .existing(playlist)
        } else {
            destination = .newPlaylist(name: playlistName.trimmingCharacters(in: .whitespaces))
        }

        do {
            let summary = try await AppleMusicPlaylistExporter.export(tracks: tracks, to: destination)
            var message = "Added \(summary.added) to “\(summary.playlistName)”"
            if summary.skipped > 0 { message += " · \(summary.skipped) skipped" }
            model.toasts.show(message, symbol: "music.note.list")
            var ledger = CoverOfferLedger()
            let key = Self.coverKey(destination: destination, name: summary.playlistName)
            if summary.added > 0, ledger.claim(key) {
                coverOffer = CoverOffer(playlistKey: key, title: summary.playlistName)
            } else {
                dismiss()
            }
        } catch {
            model.toasts.error(error.localizedDescription)
        }
    }

    /// Which playlist a cover offer is for: the library ID for an existing
    /// playlist, else the new playlist's name.
    nonisolated static func coverKey(destination: AppleMusicPlaylistExporter.Destination, name: String) -> String {
        if case .existing(let playlist) = destination { return "export." + playlist.id }
        return "export.name." + name
    }
}
