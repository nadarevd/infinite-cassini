import SwiftUI

/// Everything below the search field, one view per phase.
///
/// A switch and nothing else, so a new state is a new case here and a new
/// view, never a new flag threaded through the existing ones.
struct SongSearchContent<Header: View>: View {
    var search: SongSearchModel
    var onSelect: (MusicTrack) -> Void
    /// Pinned above the shelves, inside their scroll view. The signup song
    /// step puts the chosen song here; planting has nothing to pin.
    @ViewBuilder var header: () -> Header

    var body: some View {
        switch search.phase {
        case .idle:
            SongSearchShelves(search: search, onSelect: onSelect, header: header)
        case .searching:
            SongSearchSkeletonList(catalogName: search.catalogName)
        case .results(let results):
            SongSearchResultsList(results: results, onSelect: onSelect)
        case .noResults(let query):
            SongSearchMessage {
                IconMessageView(
                    symbol: "magnifyingglass",
                    title: "No results for “\(query)”",
                    message: "Check the spelling, or try the artist or album name.")
            }
        case .failed(let message):
            SongSearchMessage {
                IconMessageView(
                    symbol: "wifi.exclamationmark",
                    title: "Couldn't search \(search.catalogName)",
                    message: message,
                    action: .init(title: "Try again", perform: search.retry))
            }
        }
    }
}

extension SongSearchContent where Header == EmptyView {
    init(search: SongSearchModel, onSelect: @escaping (MusicTrack) -> Void) {
        self.init(search: search, onSelect: onSelect, header: { EmptyView() })
    }
}

/// Before anything is typed: what is popular, and what you have been playing.
///
/// Never your own garden. A song you already planted or collected is the one
/// song the sheet should not nudge you to plant again.
private struct SongSearchShelves<Header: View>: View {
    var search: SongSearchModel
    var onSelect: (MusicTrack) -> Void
    var header: () -> Header

    var body: some View {
        if search.popular.isEmpty && search.recent.isEmpty && Header.self == EmptyView.self {
            SongSearchMessage {
                IconMessageView(
                    symbol: "music.note",
                    title: "Find a song to plant",
                    message: "Search \(search.catalogName) and leave a song here for someone to find.")
            }
        } else {
            ScrollView {
                VStack(spacing: 8) {
                    header()
                    CoverShelf(title: "Popular songs", detail: search.catalogName,
                               tracks: search.popular, onSelect: onSelect)
                    CoverShelf(title: "Recently listened to",
                               tracks: search.recent, onSelect: onSelect)
                }
                .padding(.bottom, 24)
            }
        }
    }
}

private struct SongSearchResultsList: View {
    var results: SongSearchResults
    var onSelect: (MusicTrack) -> Void

    @Environment(\.listInset) private var inset

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                // The catalog that answered, which is not the chosen one when
                // an Apple Music search fell back to the preview catalog.
                SectionHeader(title: "Top result", detail: results.top.provider.catalogName)
                TopResultCard(track: results.top) { onSelect(results.top) }

                if !results.others.isEmpty {
                    SectionHeader(title: "Songs")
                    ForEach(results.others) { track in
                        TrackRow(track: track) { onSelect(track) }
                        Divider().padding(.leading, TrackRow.dividerInset(listInset: inset))
                    }
                }
            }
            .padding(.bottom, 24)
        }
    }
}

private struct SongSearchSkeletonList: View {
    var catalogName: String
    static let rows = 7

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeader(title: "Songs", detail: catalogName)
            ForEach(0..<Self.rows, id: \.self) { index in
                // Fades down the list, so it reads as "more coming" rather
                // than seven empty songs.
                TrackRowSkeleton().opacity(1 - Double(index) * 0.11)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Searching")
    }
}

/// Places a message where the eye lands after the search field.
private struct SongSearchMessage<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        ScrollView {
            content().padding(.top, 72)
        }
    }
}
