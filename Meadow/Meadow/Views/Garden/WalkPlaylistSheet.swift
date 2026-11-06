import MapKit
import SwiftUI

/// "My way home is not 6 km, it's 12 songs." Pick where you're walking,
/// Apple Maps says how long it takes on foot, and your garden fills that
/// time. Save sends it to Apple Music as a new playlist.
///
/// Free for everyone. Nothing typed or found here is stored or sent to
/// Meadow's server: the search and the route are Apple Maps', on this iPhone.
struct WalkPlaylistSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var search = HomeSearch()
    @State private var query = ""
    @State private var destinationName: String?
    @State private var walk: TimeInterval?
    @State private var pick: WalkPlaylist.Pick?
    @State private var isRouting = false
    @State private var isSaving = false
    @FocusState private var isSearching: Bool

    private var garden: [MusicTrack] { model.collectedSeeds.map(\.track) }

    var body: some View {
        NavigationStack {
            List {
                if let pick, let walk, let destinationName {
                    result(pick, walk: walk, to: destinationName)
                } else {
                    destinations
                }
            }
            .navigationTitle("Walk playlist")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always),
                        prompt: "Where are you walking?")
            .searchFocused($isSearching)
            .onChange(of: query) { _, text in
                search.update(text, near: region)
                if !text.isEmpty { clearResult() }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                }
            }
            .overlay {
                if isRouting { ProgressView("Asking Apple Maps…") }
            }
            #if DEBUG
            // MEADOW_WALK_TO=lat,lon plans a walk there on open, for screenshots.
            .task {
                let parts = (ProcessInfo.processInfo.environment["MEADOW_WALK_TO"] ?? "")
                    .split(separator: ",").compactMap { Double($0) }
                guard parts.count == 2 else { return }
                try? await Task.sleep(for: .seconds(1))
                route(to: CLLocationCoordinate2D(latitude: parts[0], longitude: parts[1]), named: "Union Station")
            }
            #endif
        }
    }

    // MARK: Pick a destination

    @ViewBuilder private var destinations: some View {
        Section {
            if query.isEmpty, let home = model.settings.autoPlantHome {
                Button {
                    route(to: CLLocationCoordinate2D(latitude: home.latitude, longitude: home.longitude), named: "Home")
                } label: {
                    Label("Home", systemImage: "house.fill")
                }
                .tint(.primary)
            }
            ForEach(search.completions, id: \.self) { completion in
                Button { choose(completion) } label: {
                    VStack(alignment: .leading) {
                        Text(completion.title).foregroundStyle(.primary)
                        if !completion.subtitle.isEmpty {
                            Text(completion.subtitle).font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                }
                .tint(.primary)
            }
            if search.failed, search.completions.isEmpty, !query.isEmpty {
                Text("No matches. Try a street or a place.").foregroundStyle(.secondary)
            }
        } footer: {
            Text("Your walk, measured in songs. Meadow fills the time it takes on foot with songs from your garden.")
        }
    }

    // MARK: The playlist

    @ViewBuilder private func result(_ pick: WalkPlaylist.Pick, walk: TimeInterval, to place: String) -> some View {
        Section {
            VStack(alignment: .leading, spacing: 4) {
                Text("\(WalkPlaylist.minutesText(walk)) walk to \(place)")
                    .font(.headline)
                Text("\(pick.tracks.count) \(pick.tracks.count == 1 ? "song" : "songs") · \(WalkPlaylist.minutesText(pick.total))")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                if pick.isShort {
                    Text("Your garden runs out before you arrive. Collect more seeds and the walk fills up.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 4)
        }
        Section {
            ForEach(Array(pick.tracks.enumerated()), id: \.offset) { index, track in
                HStack(spacing: 12) {
                    Text("\(index + 1)")
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .frame(width: 22, alignment: .trailing)
                    VStack(alignment: .leading) {
                        Text(track.title).lineLimit(1)
                        Text(track.artistName).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer()
                    if let length = track.durationFormatted {
                        Text(length).font(.footnote.monospacedDigit()).foregroundStyle(.secondary)
                    }
                }
            }
        }
        Section {
            Button {
                save(pick, to: place)
            } label: {
                Label(isSaving ? "Saving…" : "Save to Apple Music", systemImage: "music.note.list")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.glassProminent)
            .controlSize(.large)
            .disabled(isSaving)
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            Button {
                shuffle()
            } label: {
                Label("Shuffle", systemImage: "shuffle").frame(maxWidth: .infinity)
            }
            .buttonStyle(.glass)
            .controlSize(.large)
            .disabled(isSaving)
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
        }
    }

    // MARK: Actions

    private var region: MKCoordinateRegion? {
        model.location.currentCoordinate.map {
            MKCoordinateRegion(center: $0, latitudinalMeters: 20_000, longitudinalMeters: 20_000)
        }
    }

    private func clearResult() {
        pick = nil
        walk = nil
        destinationName = nil
    }

    private func choose(_ completion: MKLocalSearchCompletion) {
        Task {
            guard let coordinate = await search.coordinate(of: completion) else {
                model.toasts.show("Maps could not find that place. Try another.", symbol: "mappin.slash")
                return
            }
            route(to: coordinate, named: completion.title)
        }
    }

    private func route(to destination: CLLocationCoordinate2D, named name: String) {
        guard !garden.isEmpty else {
            model.toasts.show("Collect some seeds first 🌱", symbol: "basket")
            return
        }
        isSearching = false
        isRouting = true
        Task {
            defer { isRouting = false }
            let request = MKDirections.Request()
            request.source = .forCurrentLocation()
            request.destination = MKMapItem(location: CLLocation(latitude: destination.latitude,
                                                                 longitude: destination.longitude), address: nil)
            request.transportType = .walking
            guard let seconds = try? await MKDirections(request: request).calculateETA().expectedTravelTime else {
                model.toasts.show("Apple Maps has no walking route there.", symbol: "figure.walk")
                return
            }
            guard WalkPlaylist.walkRange.contains(seconds) else {
                model.toasts.show(seconds < WalkPlaylist.walkRange.lowerBound
                                  ? "You're already there 🌱" : "That walk is longer than six hours.",
                                  symbol: "figure.walk")
                return
            }
            query = ""
            walk = seconds
            destinationName = name
            pick = WalkPlaylist.pick(for: seconds, from: garden)
        }
    }

    private func shuffle() {
        guard let walk else { return }
        withAnimation { pick = WalkPlaylist.pick(for: walk, from: garden) }
    }

    private func save(_ pick: WalkPlaylist.Pick, to place: String) {
        isSaving = true
        Task {
            defer { isSaving = false }
            let name = WalkPlaylist.playlistName(destination: place, songs: pick.tracks.count)
            do {
                let summary = try await AppleMusicPlaylistExporter.export(tracks: pick.tracks, to: .newPlaylist(name: name))
                model.toasts.show("Added \(summary.added) songs to “\(summary.playlistName)” in Apple Music",
                                  symbol: "music.note.list")
                dismiss()
            } catch {
                model.toasts.error(error.localizedDescription)
            }
        }
    }
}
