import SwiftUI

/// The garden's covers as a pinchable grid, after the Photos app.
///
/// Four layouts, 7, 5 and 3 columns and a single cover, and no jump between
/// them. While a pinch is live every layout near the current size is drawn at
/// once, each scaled to the size the fingers asked for and placed so the cover
/// under them sits in the same spot, and the two nearest cross-fade by how
/// close the size is to each. Letting go springs to the nearest layout. The
/// scroll view moves at the same instant, so the pinched cover stays where it
/// was instead of the grid re-flowing out from under the finger.
///
/// The layout is a plain uniform grid, no month headers, so every cover's
/// position is simple arithmetic; that is what lets the layouts line up.
struct GardenPhotoGrid: View {
    var seeds: [Seed]
    var open: (Seed) -> Void
    /// Scrolls the parent by this much, in points, and returns how far it
    /// actually went (less near the top). Used when a pinch settles.
    var scrollBy: (CGFloat) -> CGFloat

    /// Columns per layout, densest first.
    static let levels = [7, 5, 3, 1]
    private static let spacing: CGFloat = 2

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var level = 3
    @State private var width: CGFloat = 0
    /// The tile size the fingers are asking for; nil at rest on `level`.
    @State private var liveTile: CGFloat?
    /// The cover the pinch started on, and where it is drawn right now, in
    /// grid coordinates.
    @State private var anchorIndex = 0
    @State private var anchorCenter: CGPoint = .zero
    @State private var pinchStart: PinchStart?
    /// Whether a pinch is, or just was, going on, so a finger on a cover
    /// never opens it.
    @State private var tapGuard = PinchTapGuard()

    private struct PinchStart {
        var tile: CGFloat
        var center: CGPoint
        var location: CGPoint
    }

    var body: some View {
        let current = liveTile ?? tile(level)
        let weights = weights(for: current)

        ZStack(alignment: .topLeading) {
            ForEach(Self.levels, id: \.self) { columns in
                let weight = weights[columns] ?? 0
                if columns == level || weight > 0 {
                    layer(columns, current: current)
                        .opacity(weight)
                        // Only the settled layout sizes the scroll content;
                        // the others are drawn over it for the length of a pinch.
                        .frame(height: columns == level ? gridHeight(columns) : 0, alignment: .top)
                        .allowsHitTesting(columns == level && liveTile == nil)
                        .transition(.opacity)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .contentShape(.rect)
        .simultaneousGesture(pinch)
        .accessibilityElement(children: .contain)
        .accessibilityAdjustableAction { direction in
            // Swipe up for bigger covers, down for more of them.
            guard let index = Self.levels.firstIndex(of: level) else { return }
            let next = direction == .increment ? index + 1 : index - 1
            guard Self.levels.indices.contains(next) else { return }
            withAnimation(reduceMotion ? nil : .spring(response: 0.38, dampingFraction: 0.9)) {
                level = Self.levels[next]
            }
        }
    }

    // MARK: - Layout arithmetic

    private func tile(_ columns: Int) -> CGFloat {
        guard width > 0 else { return 1 }
        return (width - Self.spacing * CGFloat(columns - 1)) / CGFloat(columns)
    }

    private func center(_ index: Int, _ columns: Int) -> CGPoint {
        let t = tile(columns), step = t + Self.spacing
        return CGPoint(x: CGFloat(index % columns) * step + t / 2,
                       y: CGFloat(index / columns) * step + t / 2)
    }

    private func index(at point: CGPoint, _ columns: Int) -> Int {
        let step = tile(columns) + Self.spacing
        let column = min(max(Int(point.x / step), 0), columns - 1)
        let row = max(Int(point.y / step), 0)
        return min(row * columns + column, max(seeds.count - 1, 0))
    }

    private func gridHeight(_ columns: Int) -> CGFloat {
        let rows = (seeds.count + columns - 1) / columns
        return rows == 0 ? 0 : CGFloat(rows) * tile(columns) + CGFloat(rows - 1) * Self.spacing
    }

    /// How much of each layout shows at a tile size: the two whose sizes
    /// bracket it, blended by how close it is to each.
    private func weights(for current: CGFloat) -> [Int: Double] {
        let bySize = Self.levels // densest (smallest tile) first
        guard let smallest = bySize.first, let largest = bySize.last else { return [:] }
        if current <= tile(smallest) { return [smallest: 1] }
        if current >= tile(largest) { return [largest: 1] }
        for (a, b) in zip(bySize, bySize.dropFirst()) where current <= tile(b) {
            let t = Double((current - tile(a)) / (tile(b) - tile(a)))
            return [a: 1 - t, b: t]
        }
        return [largest: 1]
    }

    // MARK: - Drawing

    /// One layout, scaled to the live size and moved so the anchored cover
    /// is where the fingers have it.
    private func layer(_ columns: Int, current: CGFloat) -> some View {
        let scale = current / tile(columns)
        let own = center(anchorIndex, columns)
        let offset = liveTile == nil ? .zero
            : CGSize(width: anchorCenter.x - own.x * scale, height: anchorCenter.y - own.y * scale)

        return LazyVGrid(columns: Array(repeating: GridItem(.fixed(tile(columns)), spacing: Self.spacing),
                                        count: columns),
                         spacing: Self.spacing) {
            ForEach(seeds) { seed in
                cover(seed, size: tile(columns), captioned: columns == 1)
                    .id(columns == level ? seed.id : nil)
            }
        }
        .scaleEffect(scale, anchor: .topLeading)
        .offset(offset)
    }

    private func cover(_ seed: Seed, size: CGFloat, captioned: Bool) -> some View {
    ArtworkView(url: seed.track.artworkURL, size: size, cornerRadius: 0)
            .frame(width: size, height: size)
            .clipped()
            .overlay(alignment: .bottomLeading) {
                // At one cover per row there is room to say what it is,
                // the way Photos shows a date on a single photo.
                if captioned {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(seed.track.title).font(.headline)
                        Text(seed.track.artistName).font(.subheadline).opacity(0.8)
                    }
                    .lineLimit(1)
                    .foregroundStyle(.white)
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(LinearGradient(colors: [.clear, .black.opacity(0.55)],
                                               startPoint: .top, endPoint: .bottom))
                }
            }
        .contentShape(.rect)
        // A tap gesture rather than a Button: the Button fired as a finger
        // landed or lifted during a pinch and opened Now Playing. A tap is
        // honoured only when no pinch is, or has just been, in progress.
        .onTapGesture {
            guard tapGuard.allowsTap(at: .now) else { return }
            open(seed)
        }
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { open(seed) }
        .accessibilityLabel("\(seed.track.title), \(seed.track.artistName)")
    }

    // MARK: - Pinch

    private var pinch: some Gesture {
        MagnifyGesture(minimumScaleDelta: 0.01)
            .onChanged { value in
                tapGuard.pinchChanged(at: .now)
                if pinchStart == nil {
                    let i = index(at: value.startLocation, level)
                    anchorIndex = i
                    pinchStart = PinchStart(tile: liveTile ?? tile(level),
                                            center: liveTile == nil ? center(i, level) : anchorCenter,
                                            location: value.startLocation)
                }
                guard let start = pinchStart else { return }
                let live = rubberBand(start.tile * value.magnification)
                let ratio = live / start.tile
                liveTile = live
                // The cover keeps the same place relative to the fingers.
                anchorCenter = CGPoint(
                    x: start.location.x + (start.center.x - start.location.x) * ratio,
                    y: start.location.y + (start.center.y - start.location.y) * ratio)
            }
            .onEnded { _ in
                tapGuard.pinchEnded(at: .now)
                settle()
            }
    }

    /// Past the densest and the largest layouts the pinch still gives a
    /// little, then resists, so the ends feel like ends rather than walls.
    private func rubberBand(_ raw: CGFloat) -> CGFloat {
        let low = tile(Self.levels.first ?? 7), high = tile(Self.levels.last ?? 1)
        if raw < low { return low * pow(raw / low, 0.3) }
        if raw > high { return high * pow(raw / high, 0.3) }
        return raw
    }

    /// Lands on the nearest layout without the pinched cover jumping.
    ///
    /// The new layout would put that cover somewhere else in the column, so
    /// the scroll view moves by the difference first, in the same frame, and
    /// the spring only has to carry the cover the rest of the way into its
    /// slot, mostly sideways and in size.
    private func settle() {
        pinchStart = nil
        guard let current = liveTile else { return }
        let target = Self.levels.min { abs(tile($0) - current) < abs(tile($1) - current) } ?? level
        let natural = center(anchorIndex, target)

        var instant = Transaction()
        instant.disablesAnimations = true
        withTransaction(instant) {
            level = target
            anchorCenter.y += scrollBy(natural.y - anchorCenter.y)
        }
        withAnimation(reduceMotion ? nil : .spring(response: 0.38, dampingFraction: 0.9)) {
            liveTile = tile(target)
            anchorCenter = natural
        } completion: {
            if pinchStart == nil { liveTile = nil }
        }
    }
}

/// Keeps a pinch from also being a tap. Pure, with the time passed in.
///
/// A pinch with a finger on a cover used to open that album: the cover's tap
/// fired as a finger landed or lifted. A tap counts only when no pinch is
/// live and none ended in the last `cooldown`, which covers the fingers
/// coming off one at a time.
struct PinchTapGuard: Equatable {
    static let cooldown: TimeInterval = 0.4
    private(set) var isPinching = false
    private var lastActivity: Date?

    mutating func pinchChanged(at now: Date) {
        isPinching = true
        lastActivity = now
    }

    mutating func pinchEnded(at now: Date) {
        isPinching = false
        lastActivity = now
    }

    func allowsTap(at now: Date) -> Bool {
        guard !isPinching else { return false }
        guard let lastActivity else { return true }
        return now.timeIntervalSince(lastActivity) >= Self.cooldown
    }
}
