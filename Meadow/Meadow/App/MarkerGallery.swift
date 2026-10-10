#if DEBUG
import SwiftUI

/// The `markers` autopilot scene: every skin and state, laid out like Figma
/// `Meadow/Markers` (02 materials, 03 states, 07 taper QA, 05 motion) for
/// side-by-side checks. `MEADOW_MARKERS_PAGE` picks the page:
/// `materials` (default), `states`, `taper`, `motion`.
struct MarkerGallery: View {
    @Environment(\.colorScheme) private var scheme
    private let page = ProcessInfo.processInfo.environment["MEADOW_MARKERS_PAGE"] ?? "materials"
    private let skins = MarkerSkinCatalog.bundled.skins
    private static let art = ["TourArtCrazyForm", "TourArtLoveMaze", "TourArtNightjob", "TourArtPinkWhite",
                              "TourArtSOS", "TourArtSeaOfCloud", "TourArtIceman", "TourArtThankMeLater",
                              "TourArtVolumeAlpha", "TourArtDeathOfPeaceOfMind"]

    var body: some View {
        ZStack {
            // Figma's dark and light map crops.
            (scheme == .dark ? Color(markerHex: "#0E3B3A") : Color(markerHex: "#DCEEE2")).ignoresSafeArea()
            if page == "motion" {
                motion
            } else {
                ScrollView {
                    switch page {
                    case "states": states
                    case "taper": taper
                    default: materials
                    }
                }
            }
        }
    }

    private func marker(_ skin: MarkerSkinDefinition, _ shape: MarkerShape, art index: Int,
                        state: MarkerState = MarkerState(), selected: Bool = false) -> some View {
        MarkerView(skin: skin, shape: shape, state: state, isSelected: selected) {
            Image(Self.art[index % Self.art.count]).resizable().scaledToFill()
        }
    }

    /// 02: every skin, circle over square, at 2×.
    private var materials: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(104), spacing: 28), count: 3), spacing: 10) {
            ForEach(Array(skins.enumerated()), id: \.offset) { index, skin in
                VStack(spacing: 4) {
                    Text(skin.name).font(.caption2.bold())
                    HStack(spacing: 8) {
                        ForEach(MarkerShape.allCases, id: \.self) { shape in
                            marker(skin, shape, art: index)
                        }
                    }
                    .scaleEffect(1.0)
                }
            }
        }
        .padding(.top, 60)
    }

    /// 03: the six states on Matte, then Figma's four combinations, at 2×.
    private var states: some View {
        let matte = MarkerSkin.matte.definition
        let rows = [
            Sample("Default", .matte, MarkerState()), Sample("Selected", .matte, MarkerState(), selected: true),
            Sample("Collected", .matte, MarkerState(isCollected: true)),
            Sample("Expiring", .matte, MarkerState(isExpiring: true)),
            Sample("Owned", .matte, MarkerState(isOwned: true)), Sample("Liked", .matte, MarkerState(isLiked: true))
        ]
        let combos = [
            Sample("Collected + liked", .iridescent, MarkerState(isCollected: true, isLiked: true)),
            Sample("Expiring + selected", .metallicGold, MarkerState(isExpiring: true), selected: true),
            Sample("Owned + liked", .cherryBlossom, MarkerState(isOwned: true, isLiked: true)),
            Sample("Glass + expiring + selected", .liquidGlass, MarkerState(isExpiring: true), selected: true)
        ]
        return VStack(spacing: 24) {
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(56), spacing: 12), count: 3), spacing: 8) {
                ForEach(rows.indices, id: \.self) { index in
                    VStack {
                        marker(matte, .circle, art: 0, state: rows[index].state, selected: rows[index].selected)
                        Text(rows[index].name).font(.system(size: 7))
                    }
                }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(64), spacing: 16), count: 2), spacing: 16) {
                ForEach(combos.indices, id: \.self) { index in
                    marker(combos[index].skin.definition, .circle, art: index + 3,
                           state: combos[index].state, selected: combos[index].selected)
                }
            }
        }
        .scaleEffect(2, anchor: .top)
        .padding(.top, 80)
    }

    private struct Sample {
        var name: String
        var skin: MarkerSkin
        var state: MarkerState
        var selected = false

        init(_ name: String, _ skin: MarkerSkin, _ state: MarkerState, selected: Bool = false) {
            (self.name, self.skin, self.state, self.selected) = (name, skin, state, selected)
        }
    }

    /// 07: the taper join of every skin and shape, y 32 to 66, at 4×.
    private var taper: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(88), spacing: 8), count: 4), spacing: 8) {
            ForEach(0..<skins.count * 2, id: \.self) { cell in
                let index = cell / 2
                let skin = skins[index]
                let shape: MarkerShape = cell % 2 == 0 ? .circle : .square
                marker(skin, shape, art: index)
                    .scaleEffect(4, anchor: UnitPoint(x: 0.5, y: 49 / 66))
                    .frame(width: 88, height: 136)
                    .clipped()
                    .border(Color.white.opacity(0.12))
            }
        }
        .padding(.top, 60)
    }

    /// 05: Cherry Blossom and Vinyl selected and deselected every two seconds, at 2.5×.
    private var motion: some View {
        TimelineView(.periodic(from: .now, by: 2)) { context in
            let selected = Int(context.date.timeIntervalSinceReferenceDate / 2) % 2 == 0
            VStack(spacing: 24) {
                marker(MarkerSkin.cherryBlossom.definition, .circle, art: 5, selected: selected)
                marker(MarkerSkin.vinylEdition.definition, .circle, art: 6, selected: selected)
                marker(MarkerSkin.liquidGlass.definition, .circle, art: 7, selected: selected)
            }
            .scaleEffect(2.5)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
#endif
