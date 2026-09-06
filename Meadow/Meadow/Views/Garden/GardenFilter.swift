import SwiftUI

/// How a garden gets narrowed down.
///
/// Its own type rather than a pile of `@State` in the view, because a garden
/// only grows: sorting, genre and stage all have to compose, and every future
/// facet — rarity, planter, city — is a case here and a row in the sheet rather
/// than another boolean threaded through a list.
struct GardenFilter: Equatable {
    var search = ""
    var genre: String?
    var stage: Seed.GrowthStage?
    var sort: Sort = .newest

    enum Sort: String, CaseIterable, Identifiable {
        case newest, oldest, title, artist, popular

        var id: String { rawValue }

        var title: String {
            switch self {
            case .newest:  return "Newest first"
            case .oldest:  return "Oldest first"
            case .title:   return "Song A–Z"
            case .artist:  return "Artist A–Z"
            case .popular: return "Most picked up"
            }
        }
    }

    /// True when anything is narrowing the list, so the view can offer a way
    /// out without guessing.
    var isNarrowing: Bool {
        !search.trimmingCharacters(in: .whitespaces).isEmpty || genre != nil || stage != nil
    }

    var activeCount: Int {
        [!search.trimmingCharacters(in: .whitespaces).isEmpty, genre != nil, stage != nil]
            .filter { $0 }.count
    }

    mutating func clear() {
        search = ""
        genre = nil
        stage = nil
    }

    /// Applied in one place so the list, the count and the empty state can
    /// never disagree about what is being shown.
    func apply(to seeds: [Seed]) -> [Seed] {
        let query = search.trimmingCharacters(in: .whitespaces).lowercased()
        let matched = seeds.filter { seed in
            if let genre, seed.track.genre != genre { return false }
            if let stage, seed.growthStage != stage { return false }
            guard !query.isEmpty else { return true }
            return seed.track.title.lowercased().contains(query)
                || seed.track.artistName.lowercased().contains(query)
                || (seed.track.albumName?.lowercased().contains(query) ?? false)
        }
        return matched.sorted(by: sort.comparator)
    }
}

extension GardenFilter.Sort {
    var comparator: (Seed, Seed) -> Bool {
        switch self {
        case .newest:  return { $0.createdAt > $1.createdAt }
        case .oldest:  return { $0.createdAt < $1.createdAt }
        case .title:   return { $0.track.title.localizedCaseInsensitiveCompare($1.track.title) == .orderedAscending }
        case .artist:  return { $0.track.artistName.localizedCaseInsensitiveCompare($1.track.artistName) == .orderedAscending }
        case .popular: return { $0.pickUpCount > $1.pickUpCount }
        }
    }
}

/// The sheet behind the filter button.
struct GardenFilterSheet: View {
    @Binding var filter: GardenFilter
    /// Only the genres actually present, so the list never offers a filter
    /// that would empty the garden.
    let genres: [String]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("Sort") {
                    Picker("Sort", selection: $filter.sort) {
                        ForEach(GardenFilter.Sort.allCases) { sort in
                            Text(sort.title).tag(sort)
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                }

                Section("Growth") {
                    stageRow(nil, title: "Any stage", symbol: "circle.dashed")
                    stageRow(.sprout, title: "Sprout", symbol: "leaf.fill")
                    stageRow(.bloom, title: "Bloom", symbol: "camera.macro")
                    stageRow(.tree, title: "Tree", symbol: "tree.fill")
                }

                if !genres.isEmpty {
                    Section("Genre") {
                        genreRow(nil, title: "Any genre")
                        ForEach(genres, id: \.self) { genre in
                            genreRow(genre, title: genre)
                        }
                    }
                }
            }
            .navigationTitle("Filter garden")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Clear") { filter.clear() }
                        .disabled(!filter.isNarrowing)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func stageRow(_ stage: Seed.GrowthStage?, title: String, symbol: String) -> some View {
        Button {
            filter.stage = stage
        } label: {
            HStack {
                Label(title, systemImage: symbol)
                    .foregroundStyle(.primary)
                Spacer()
                if filter.stage == stage {
                    Image(systemName: "checkmark").foregroundStyle(Color.accentColor)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    private func genreRow(_ genre: String?, title: String) -> some View {
        Button {
            filter.genre = genre
        } label: {
            HStack {
                Text(title).foregroundStyle(.primary)
                Spacer()
                if filter.genre == genre {
                    Image(systemName: "checkmark").foregroundStyle(Color.accentColor)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}
