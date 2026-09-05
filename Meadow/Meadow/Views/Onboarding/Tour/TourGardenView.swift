import SwiftUI

/// The garden tab as the tour shows it — a collection that keeps arriving.
///
/// The list scrolls itself, forever, and it never ends because it never really
/// begins: only the rows that fit on screen exist, and each frame they are
/// re-dealt from further along the list and slid by the remainder. Walking a
/// long stack under a clip is the obvious way to write this and the wrong one —
/// two copies of thirty rows is a 12,960px layer, which is past Metal's 8192px
/// limit and takes the app down on sight.
struct TourGardenView: View {
    /// Room to leave at the top and bottom for the tour's own copy and controls.
    var topInset: CGFloat = 0
    var bottomInset: CGFloat = 0

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date()

    private let songs = TourFixtures.gardenSongs
    private let rowHeight: CGFloat = 72
    /// About a second and a half a row: slow enough to read a title, quick
    /// enough that the list is visibly alive.
    private var pointsPerSecond: Double { Double(rowHeight) / 1.45 }

    var body: some View {
        VStack(spacing: 0) {
            filter
                .padding(.horizontal, 20)
                // Clear of the tour's headline, which sits directly above.
                .padding(.top, 22)
                .padding(.bottom, 16)

            marquee
        }
        .padding(.top, topInset)
        .padding(.bottom, bottomInset)
        .background(Meadow.paper)
    }

    private var marquee: some View {
        GeometryReader { geo in
            // One spare row at each end, so a row is already in place before it
            // is needed and only leaves once it is fully out of sight.
            let visible = Int((geo.size.height / rowHeight).rounded(.up)) + 2

            // Capped at 30fps: at this speed that is two points a frame, which
            // is smooth, and it keeps a per-frame rebuild off the display's
            // full refresh rate.
            TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { timeline in
                let travelled = reduceMotion
                    ? 0
                    : pointsPerSecond * timeline.date.timeIntervalSince(start)
                let first = Int((travelled / Double(rowHeight)).rounded(.down))
                let slide = travelled - Double(first) * Double(rowHeight)

                VStack(spacing: 0) {
                    ForEach(Array(0..<visible), id: \.self) { step in
                        row(songs[(first + step) % songs.count])
                            .frame(height: rowHeight)
                    }
                }
                .offset(y: -slide)
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .top)
            .clipped()
            // Painted over the list rather than masked into it: the background
            // here is opaque, so fading to its colour looks the same and costs
            // no offscreen pass.
            .overlay(alignment: .top) { edge(fadingFrom: .top) }
            .overlay(alignment: .bottom) { edge(fadingFrom: .bottom) }
        }
        .accessibilityHidden(true)
    }

    private var filter: some View {
        HStack(spacing: 0) {
            segment("Planted", selected: false)
            segment("Collected", selected: true)
        }
        .background(Color.white.opacity(0.08), in: Capsule())
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func segment(_ title: String, selected: Bool) -> some View {
        Text(title)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(selected ? .black : .white.opacity(0.6))
            .padding(.horizontal, 18)
            .padding(.vertical, 8)
            .background(selected ? AnyShapeStyle(.white) : AnyShapeStyle(.clear), in: Capsule())
    }

    /// Rows arrive and leave through a fade rather than a hard edge, which is
    /// what stops a loop reading as a loop.
    private func edge(fadingFrom side: VerticalAlignment) -> some View {
        LinearGradient(colors: [Meadow.paper, Meadow.paper.opacity(0)],
                       startPoint: side == .top ? .top : .bottom,
                       endPoint: side == .top ? .bottom : .top)
            .frame(height: side == .top ? 26 : 68)
            .allowsHitTesting(false)
    }

    private func row(_ song: TourFixtures.GardenSong) -> some View {
        HStack(spacing: 12) {
            // Straight from the catalog rather than through a URL: the list
            // re-deals every frame, and UIKit already has these decoded.
            Image(song.cover)
                .resizable()
                .scaledToFill()
                .frame(width: 52, height: 52)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(song.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(song.artist)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.55))
                    .lineLimit(1)
            }

            Spacer(minLength: 0)

            Image(systemName: "play.circle.fill")
                .font(.system(size: 24))
                .foregroundStyle(Meadow.accent)
        }
        .padding(.horizontal, 20)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(.white.opacity(0.07))
                .frame(height: 1)
                .padding(.leading, 84)
        }
    }
}
