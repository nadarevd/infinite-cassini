import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

/// Meadow's green, repeated here because the extension cannot see the app's
/// `Theme`. Keep the two in step.
private let meadowGreen = Color(red: 0.26, green: 0.78, blue: 0.48)
/// The dark field the Dynamic Island pieces are drawn against.
private let meadowNight = Color(red: 0.05, green: 0.09, blue: 0.07)

/// The Lock Screen card's palette. Follows the system appearance: a plain
/// white card with near-black type in light mode, Apple's neutral dark grey
/// (not tinted) with white type in dark mode. The values live in the
/// extension's asset catalog, because a Live Activity is archived before it
/// is drawn and only named colours keep their light and dark variants.
private enum Card {
    static let background = Color("CardBackground")
    static let primary = Color("CardPrimary")
    static let secondary = Color("CardSecondary")
    static let hairline = Color("CardHairline")
    static let coverBorder = Color("CardCoverBorder")
    static let track = Color("CardTrack")
    static let nowDot = Color("CardNowDot")
    static let fill = Color("CardFill")
    static let trailGreen = Color(red: 0x42 / 255, green: 0xC7 / 255, blue: 0x7A / 255)
}

/// The auto-collect session, drawn wherever iOS puts a Live Activity.
///
/// Every moving part is drawn by the system from dates — the countdown with
/// `Text(timerInterval:)`, the minimal ring with `ProgressView(timerInterval:)`
/// — so the app only has to update the activity when something actually
/// happens, which is a seed being collected.
struct CollectLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: CollectActivityAttributes.self) { context in
            CollectLockScreenView(attributes: context.attributes, state: context.state)
                .activityBackgroundTint(Card.background)
                .activitySystemActionForegroundColor(Card.primary)
        } dynamicIsland: { context in
            let attributes = context.attributes
            let state = context.state
            return DynamicIsland {
                // The headline takes the room it needs; the clock column sizes
                // to its content. Without the priority iOS splits the width
                // evenly and the title truncates after a few letters.
                DynamicIslandExpandedRegion(.leading, priority: 1) {
                    IslandHeadline(attributes: attributes, state: state)
                        .dynamicIsland(verticalPlacement: .belowIfTooWide)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    IslandClock(attributes: attributes, state: state)
                        .fixedSize()
                }
                DynamicIslandExpandedRegion(.bottom) {
                    // A pickup alert is the headline alone; everything else
                    // carries the trail.
                    if state.pickedUp == 0 || state.isEnded {
                        IslandBottomRow(attributes: attributes, state: state)
                            .padding(.top, 10)
                    }
                }
            } compactLeading: {
                IslandCover(state: state, side: 24, radius: 6, markTint: meadowGreen)
            } compactTrailing: {
                IslandCountdown(attributes: attributes, state: state, size: 15)
            } minimal: {
                IslandMinimal(attributes: attributes, state: state)
            }
            .widgetURL(state.isEnded ? URL(string: "meadow://garden") : nil)
            .keylineTint(meadowGreen)
        }
    }
}

// MARK: - Lock Screen

/// The Lock Screen banner: the cover of what came in last, the time left and
/// the count, then a trail of the latest covers along the session's time with
/// a way to stop.
///
/// Four moments, all from the same layout: nothing collected yet, collecting,
/// the last few minutes, and the summary left behind once the session ends.
struct CollectLockScreenView: View {
    let attributes: CollectActivityAttributes
    let state: CollectActivityAttributes.ContentState

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 14) {
                Cover(name: state.lastSeedArtwork, side: 64, radius: 10)
                    .overlay {
                        if state.lastSeedTitle == nil {
                            Image(systemName: "leaf")
                                .font(.system(size: 22, weight: .regular))
                                .foregroundStyle(Card.secondary)
                        }
                    }
                SeedSummary(state: state)
                    .frame(maxWidth: .infinity, alignment: .leading)
                SessionClock(attributes: attributes, state: state)
                    .fixedSize()
            }

            Rectangle()
                .fill(Card.hairline)
                .frame(height: 0.5)

            HStack(spacing: 10) {
                SeedTrail(attributes: attributes, state: state)
                if !state.isEnded {
                    Button(intent: StopCollectingIntent()) {
                        Text("Stop")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Card.primary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(Card.fill, in: .capsule)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Stop auto-collect")
                }
            }
        }
        .padding(14)
        .foregroundStyle(Card.primary)
    }
}

/// "Just picked up", the title and the artist, or what the session is doing
/// while nothing has come in.
private struct SeedSummary: View {
    let state: CollectActivityAttributes.ContentState

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(eyebrow)
                .font(.system(size: 13))
                .foregroundStyle(Card.secondary)
            Text(state.lastSeedTitle ?? (state.isEnded ? "No seeds" : "No seeds yet"))
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(Card.primary)
            // Fits beside "Done", and reads as true after a one-minute Stop.
            Text(state.lastSeedArtist ?? (state.isEnded ? "None on your way" : "Keep walking"))
                .font(.system(size: 15))
                .foregroundStyle(Card.secondary)
        }
        .lineLimit(1)
    }

    private var eyebrow: String {
        switch (state.lastSeedTitle != nil, state.isEnded) {
        case (true, false): "Just picked up"
        case (true, true): "Last picked up"
        case (false, false): "Auto-collecting"
        case (false, true): "Auto-collect ended"
        }
    }
}

/// The time left above the count. The countdown is drawn by the system, so it
/// ticks without the app. Sessions with no end count up instead.
private struct SessionClock: View {
    let attributes: CollectActivityAttributes
    let state: CollectActivityAttributes.ContentState

    var body: some View {
        VStack(alignment: .trailing, spacing: 5) {
            VStack(alignment: .trailing, spacing: 0) {
                clock
                    .font(.system(size: 22, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(Card.primary)
                    .multilineTextAlignment(.trailing)
                Text(caption)
                    .font(.system(size: 13))
                    .foregroundStyle(Card.secondary)
            }
            if state.collectedCount > 0 {
                Text("\(Text("\(state.collectedCount)").fontWeight(.bold)) \(state.collectedCount == 1 ? "seed" : "seeds") collected")
                    .font(.system(size: 13))
                    .foregroundStyle(Card.secondary)
                    .contentTransition(.numericText())
            }
        }
    }

    @ViewBuilder private var clock: some View {
        if state.isEnded {
            Text("Done")
        } else if let endsAt = attributes.endsAt, endsAt > .now {
            // A timer text claims all the width it is offered, so it gets an
            // exact one: room for H:MM:SS, or M:SS in the last hour.
            Text(timerInterval: Date.now...endsAt, countsDown: true)
                .frame(width: endsAt.timeIntervalSinceNow >= 3600 ? 90 : 64, alignment: .trailing)
        } else if attributes.endsAt == nil {
            Text(timerInterval: attributes.startedAt...Date.distantFuture, countsDown: false)
                .frame(width: 90, alignment: .trailing)
        } else {
            Text("0:00")
        }
    }

    private var caption: String {
        if state.isEnded { return "session ended" }
        guard let endsAt = attributes.endsAt else { return "so far" }
        // Read when the app redraws the activity, which it does once as the
        // session enters its last minutes.
        return endsAt.timeIntervalSinceNow <= CollectActivityAttributes.finalMinutes ? "left, almost done" : "left"
    }
}

/// The session as a line: green for the time gone, grey for what is left, the
/// latest covers sitting where along it they were picked up, and a dot at the
/// end. A session with no end has no scale, so its covers simply line up.
private struct SeedTrail: View {
    let attributes: CollectActivityAttributes
    let state: CollectActivityAttributes.ContentState
    var style: TrailStyle = .card

    private let coverSide: CGFloat = 26
    private let gap: CGFloat = 4

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let positions = coverPositions(in: width - 15)
            ZStack(alignment: .leading) {
                track(width: width)
                ForEach(Array(state.trail.enumerated()), id: \.offset) { index, seed in
                    Cover(name: seed.artwork, side: coverSide, radius: 6,
                          border: Card.trailGreen, borderWidth: style.coverBorder,
                          placeholder: style.placeholder)
                        .offset(x: positions[index])
                }
                Circle()
                    .fill(state.isEnded ? Card.trailGreen : style.dot)
                    .frame(width: style.dotSide, height: style.dotSide)
                    .offset(x: width - style.dotSide)
            }
            .frame(height: proxy.size.height)
        }
        .frame(height: 40)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    @ViewBuilder
    private func track(width: CGFloat) -> some View {
        let line = width - 6
        Group {
            if state.isEnded {
                Capsule().fill(Card.trailGreen)
            } else if let endsAt = attributes.endsAt, endsAt > attributes.startedAt {
                // Drawn by the system from the dates, so it fills on its own.
                ProgressView(timerInterval: attributes.startedAt...endsAt, countsDown: false) {
                    EmptyView()
                } currentValueLabel: {
                    EmptyView()
                }
                .progressViewStyle(.linear)
                .tint(Card.trailGreen)
                .scaleEffect(y: style.lineWidth / 4)
            } else {
                Capsule().fill(style.track)
                    .overlay(alignment: .leading) {
                        Capsule().fill(Card.trailGreen)
                            .frame(width: lineupEnd)
                    }
            }
        }
        .frame(width: line, height: style.lineWidth)
        .offset(x: 3)
    }

    /// Where a lined-up trail (no end time) stops being green.
    private var lineupEnd: CGFloat {
        guard !state.trail.isEmpty else { return 0 }
        return CGFloat(state.trail.count) * (coverSide + 12) - 12
    }

    /// Each cover's leading edge. Placed by when it was collected, then
    /// nudged apart so none overlap and none run past `limit`.
    private func coverPositions(in limit: CGFloat) -> [CGFloat] {
        let count = state.trail.count
        guard count > 0 else { return [] }
        let maxX = max(0, limit - coverSide)
        guard let endsAt = attributes.endsAt, endsAt > attributes.startedAt else {
            return (0..<count).map { CGFloat($0) * (coverSide + 12) + 1 }
        }
        let span = endsAt.timeIntervalSince(attributes.startedAt)
        var xs = state.trail.map { seed in
            let fraction = min(max(seed.collectedAt.timeIntervalSince(attributes.startedAt) / span, 0), 1)
            return CGFloat(fraction) * maxX
        }
        for i in xs.indices.dropFirst() { xs[i] = max(xs[i], xs[i - 1] + coverSide + gap) }
        if let last = xs.last, last > maxX {
            xs[count - 1] = maxX
            for i in xs.indices.dropLast().reversed() { xs[i] = min(xs[i], xs[i + 1] - coverSide - gap) }
        }
        return xs.map { max($0, 1) }
    }

    private var accessibilityText: String {
        let n = state.collectedCount
        return n == 0 ? "No seeds collected yet" : "\(n) \(n == 1 ? "seed" : "seeds") collected"
    }
}

/// The trail's colours on the white card and on the island's black.
private struct TrailStyle {
    var track: Color
    var dot: Color
    var dotSide: CGFloat
    var lineWidth: CGFloat
    var coverBorder: CGFloat
    var placeholder: Color

    static let card = TrailStyle(track: Card.track, dot: Card.nowDot, dotSide: 12, lineWidth: 2,
                                 coverBorder: 0.75, placeholder: Card.fill)
    static let island = TrailStyle(track: Island.track, dot: Island.dot, dotSide: 10, lineWidth: 2,
                                   coverBorder: 1, placeholder: Island.fill)
}

/// An album cover from the App Group container, or a quiet grey square while
/// it has not arrived.
private struct Cover: View {
    let name: String?
    let side: CGFloat
    let radius: CGFloat
    var border: Color = Card.coverBorder
    var borderWidth: CGFloat = 0.5
    var placeholder: Color = Card.fill

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        Group {
            if let image = CollectArtwork.image(named: name) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                placeholder
            }
        }
        .frame(width: side, height: side)
        .clipShape(shape)
        .overlay { shape.strokeBorder(border, lineWidth: borderWidth) }
        .accessibilityHidden(true)
    }
}

// MARK: - Dynamic Island

/// The island's palette, black with Apple's dark greys.
private enum Island {
    static let secondary = Color(red: 0x8E / 255, green: 0x8E / 255, blue: 0x93 / 255)
    static let fill = Color(red: 0x2C / 255, green: 0x2C / 255, blue: 0x2E / 255)
    static let track = Color(red: 0x3A / 255, green: 0x3A / 255, blue: 0x3C / 255)
    static let dot = Color(red: 0x48 / 255, green: 0x48 / 255, blue: 0x4A / 255)
}

/// Whether the session is in its last minutes as of this render. The app
/// redraws the activity once on the way in, so this flips on time.
private func inFinalMinutes(_ attributes: CollectActivityAttributes) -> Bool {
    guard let endsAt = attributes.endsAt else { return false }
    return endsAt.timeIntervalSinceNow <= CollectActivityAttributes.finalMinutes
}

/// The newest cover, or the Meadow mark on a dark square before the first
/// pickup (and after a session that found nothing).
private struct IslandCover: View {
    let state: CollectActivityAttributes.ContentState
    let side: CGFloat
    let radius: CGFloat
    var markTint: Color = Island.secondary
    var circle = false

    var body: some View {
        if state.collectedCount == 0 {
            Image("MeadowGlyph")
                .resizable()
                .scaledToFit()
                .foregroundStyle(markTint)
                .padding(side * 0.27)
                .frame(width: side, height: side)
                .background(markTint == meadowGreen ? .clear : Island.fill,
                            in: .rect(cornerRadius: circle ? side / 2 : radius, style: .continuous))
                .accessibilityHidden(true)
        } else {
            Cover(name: state.lastSeedArtwork, side: side, radius: circle ? side / 2 : radius,
                  border: .clear, borderWidth: 0, placeholder: Island.fill)
        }
    }
}

/// The system-drawn countdown. `Text(timerInterval:)` already writes
/// H:MM:SS from an hour up and M:SS below, so only the width is ours: wide
/// enough for the digits it is showing and no wider.
private struct IslandCountdown: View {
    let attributes: CollectActivityAttributes
    let state: CollectActivityAttributes.ContentState
    let size: CGFloat

    var body: some View {
        Group {
            if state.isEnded {
                Text("Done")
            } else if let endsAt = attributes.endsAt, endsAt > .now {
                Text(timerInterval: Date.now...endsAt, countsDown: true)
                    .frame(width: endsAt.timeIntervalSinceNow >= 3600 ? size * 4.1 : size * 2.9,
                           alignment: .trailing)
            } else if attributes.endsAt == nil {
                Text(timerInterval: attributes.startedAt...Date.distantFuture, countsDown: false)
                    .frame(width: size * 4.1, alignment: .trailing)
            } else {
                Text("0:00")
            }
        }
        .font(.system(size: size, weight: .semibold))
        .monospacedDigit()
        .multilineTextAlignment(.trailing)
        .foregroundStyle(inFinalMinutes(attributes) && !state.isEnded ? meadowGreen : .white)
    }
}

/// Cover and words on the expanded island's left. Reads "Picked up" during a
/// pickup alert and "Session done" at the end.
private struct IslandHeadline: View {
    let attributes: CollectActivityAttributes
    let state: CollectActivityAttributes.ContentState

    var body: some View {
        HStack(spacing: 14) {
            IslandCover(state: state, side: 56, radius: 10)
            VStack(alignment: .leading, spacing: 1) {
                if state.pickedUp > 0 && !state.isEnded {
                    Text(state.pickedUp == 1 ? "Picked up" : "Picked up \(state.pickedUp)")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(meadowGreen)
                }
                Text(title)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.white)
                Text(subtitle)
                    .font(.system(size: 15))
                    .foregroundStyle(Island.secondary)
            }
            .lineLimit(1)
        }
        .padding(.leading, 4)
    }

    private var title: String {
        if state.isEnded { return "Session done" }
        return state.lastSeedTitle ?? "Walking for seeds"
    }

    private var subtitle: String {
        if let endedAt = state.endedAt {
            return state.collectedCount == 0 ? "No seeds this time" : summary(until: endedAt)
        }
        return state.lastSeedArtist ?? "Pickups land here"
    }

    /// "14 seeds in 2 hours".
    private func summary(until endedAt: Date) -> String {
        let n = state.collectedCount
        let seeds = n == 1 ? "1 seed" : "\(n) seeds"
        let minutes = max(1, Int(endedAt.timeIntervalSince(attributes.startedAt) / 60))
        guard minutes >= 60 else { return "\(seeds) in \(minutes) min" }
        let hours = Int((Double(minutes) / 60).rounded())
        return "\(seeds) in \(hours) \(hours == 1 ? "hour" : "hours")"
    }
}

/// Countdown, "left" and the count on the expanded island's right; the count
/// alone, large, during a pickup alert.
private struct IslandClock: View {
    let attributes: CollectActivityAttributes
    let state: CollectActivityAttributes.ContentState

    var body: some View {
        if state.isEnded {
            EmptyView()
        } else if state.pickedUp > 0 {
            VStack(alignment: .trailing, spacing: 0) {
                Text("\(state.collectedCount)")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(.white)
                    .contentTransition(.numericText())
                Text(state.collectedCount == 1 ? "seed" : "seeds")
                    .font(.system(size: 13))
                    .foregroundStyle(Island.secondary)
            }
            .padding(.trailing, 4)
        } else {
            VStack(alignment: .trailing, spacing: 0) {
                IslandCountdown(attributes: attributes, state: state, size: 22)
                Text(attributes.endsAt == nil ? "so far" : "left")
                    .font(.system(size: 13))
                    .foregroundStyle(Island.secondary)
                Text(state.collectedCount == 1 ? "1 seed" : "\(state.collectedCount) seeds")
                    .font(.system(size: 13))
                    .foregroundStyle(Island.secondary)
            }
            .padding(.trailing, 4)
        }
    }
}

/// The trail with Stop, or with "Open Garden" once the session is done.
private struct IslandBottomRow: View {
    let attributes: CollectActivityAttributes
    let state: CollectActivityAttributes.ContentState

    var body: some View {
        HStack(spacing: 24) {
            SeedTrail(attributes: attributes, state: state, style: .island)
                .frame(height: 32)
            if state.isEnded {
                Link(destination: URL(string: "meadow://garden")!) {
                    pill("Open Garden")
                }
            } else {
                Button(intent: StopCollectingIntent()) {
                    pill("Stop")
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Stop auto-collect")
            }
        }
        .padding(.horizontal, 4)
    }

    private func pill(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .frame(height: 32)
            .background(Island.fill, in: .capsule)
    }
}

/// The minimal presentation: the newest cover in a circle inside a thin ring
/// of time left, drawn by the system from the dates. A session with no end
/// draws a full ring.
private struct IslandMinimal: View {
    let attributes: CollectActivityAttributes
    let state: CollectActivityAttributes.ContentState

    var body: some View {
        ZStack {
            if let endsAt = attributes.endsAt, endsAt > attributes.startedAt, !state.isEnded {
                ProgressView(timerInterval: attributes.startedAt...endsAt, countsDown: true) {
                    EmptyView()
                } currentValueLabel: {
                    EmptyView()
                }
                .progressViewStyle(.circular)
                .tint(meadowGreen)
            } else {
                Circle().stroke(meadowGreen, lineWidth: 2)
            }
            IslandCover(state: state, side: 20, radius: 10, markTint: meadowGreen, circle: true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(state.collectedCount) seeds collected")
    }
}

// MARK: - Previews

extension CollectActivityAttributes {
    fileprivate static var preview: CollectActivityAttributes {
        CollectActivityAttributes(startedAt: .now.addingTimeInterval(-70 * 60),
                                  endsAt: .now.addingTimeInterval(102 * 60 + 10))
    }

    fileprivate static var lastMinutes: CollectActivityAttributes {
        CollectActivityAttributes(startedAt: .now.addingTimeInterval(-56 * 60),
                                  endsAt: .now.addingTimeInterval(4 * 60))
    }

    fileprivate static var untilStopped: CollectActivityAttributes {
        CollectActivityAttributes(startedAt: .now.addingTimeInterval(-25 * 60), endsAt: nil)
    }
}

extension CollectActivityAttributes.ContentState {
    fileprivate static let empty = Self(collectedCount: 0, lastSeedTitle: nil, lastSeedArtist: nil)
    fileprivate static let twelve = Self(
        collectedCount: 12, lastSeedTitle: "Green Light", lastSeedArtist: "Lorde",
        trail: [-62, -50, -38, -20, -2].map {
            CollectActivityAttributes.TrailSeed(collectedAt: .now.addingTimeInterval(Double($0) * 60))
        })
    fileprivate static let pickedUp: Self = {
        var state = twelve
        state.collectedCount = 13
        state.pickedUp = 1
        return state
    }()
    fileprivate static let pickedUpGrouped: Self = {
        var state = twelve
        state.collectedCount = 15
        state.pickedUp = 3
        return state
    }()
    fileprivate static let ended: Self = {
        var state = twelve
        state.collectedCount = 14
        state.endedAt = .now
        return state
    }()
    fileprivate static let endedEmpty = Self(collectedCount: 0, lastSeedTitle: nil, lastSeedArtist: nil,
                                             endedAt: .now)
}

#Preview("Lock Screen", as: .content, using: CollectActivityAttributes.preview) {
    CollectLiveActivity()
} contentStates: {
    CollectActivityAttributes.ContentState.empty
    CollectActivityAttributes.ContentState.twelve
    CollectActivityAttributes.ContentState.ended
}

#Preview("Last minutes", as: .content, using: CollectActivityAttributes.lastMinutes) {
    CollectLiveActivity()
} contentStates: {
    CollectActivityAttributes.ContentState.twelve
}

#Preview("Until stopped", as: .content, using: CollectActivityAttributes.untilStopped) {
    CollectLiveActivity()
} contentStates: {
    CollectActivityAttributes.ContentState.twelve
}

#Preview("Island expanded", as: .dynamicIsland(.expanded), using: CollectActivityAttributes.preview) {
    CollectLiveActivity()
} contentStates: {
    CollectActivityAttributes.ContentState.empty
    CollectActivityAttributes.ContentState.twelve
    CollectActivityAttributes.ContentState.pickedUp
    CollectActivityAttributes.ContentState.pickedUpGrouped
    CollectActivityAttributes.ContentState.ended
    CollectActivityAttributes.ContentState.endedEmpty
}

#Preview("Island expanded, last minutes", as: .dynamicIsland(.expanded), using: CollectActivityAttributes.lastMinutes) {
    CollectLiveActivity()
} contentStates: {
    CollectActivityAttributes.ContentState.twelve
}

#Preview("Island compact", as: .dynamicIsland(.compact), using: CollectActivityAttributes.preview) {
    CollectLiveActivity()
} contentStates: {
    CollectActivityAttributes.ContentState.empty
    CollectActivityAttributes.ContentState.twelve
}

#Preview("Island compact, last minutes", as: .dynamicIsland(.compact), using: CollectActivityAttributes.lastMinutes) {
    CollectLiveActivity()
} contentStates: {
    CollectActivityAttributes.ContentState.twelve
}

#Preview("Island minimal", as: .dynamicIsland(.minimal), using: CollectActivityAttributes.preview) {
    CollectLiveActivity()
} contentStates: {
    CollectActivityAttributes.ContentState.empty
    CollectActivityAttributes.ContentState.twelve
}
