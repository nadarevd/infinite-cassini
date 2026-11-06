import SwiftUI
import MapKit

/// The exploration map — Meadow's home screen. Beyond 500 m seeds only
/// rustle; inside it they are mysteries at their real spots; inside the
/// blue 50 m ring they reveal for good and can be collected (`MysteryFunnel`).
struct ExploreMapView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var camera: MapCameraPosition = .automatic
    @State private var cameraDistance: Double = 900
    /// Tilt/heading/centre are mirrored out of the live camera so that
    /// follow-the-user and recenter can rebuild a camera without flattening
    /// whatever 3D view the user set up.
    @State private var cameraPitch: Double = 0
    @State private var cameraHeading: Double = 0
    @State private var cameraCenter: CLLocationCoordinate2D?
    @State private var follow = MapFollow()
    private var isFollowing: Bool { follow.isFollowing }
    @GestureState private var isTouchingMap = false
    /// False until the camera has been put on the person with the saved
    /// tilt, heading and zoom. Before that the map shows MapKit's flat
    /// `.automatic` world view, and adopting it would overwrite the saved
    /// camera with pitch 0 on every launch.
    @State private var hasPlacedCamera = false
    @State private var selectedCluster: SeedCluster?
    /// The mystery whose card is open (`MysterySeedCard`).
    @State private var mysterySeed: Seed?
    /// Set while a stack sheet is closing, then opened once it's gone —
    /// presenting a second sheet during dismissal drops it.
    @State private var pendingSeed: Seed?
    @State private var showQuests = false
    @State private var showAppleMusic = false
    @State private var showMapColours = false
    @State private var showWalkPace = false
    @State private var showNoPlantZone = false
    @State private var showInbox = false
    /// Ground metres per screen point, for sizing the cluster radius.
    @State private var metersPerPoint: Double = 1
    @State private var mapHeight: Double = 1
    /// When the Apple Music explainer shows. A "Not now" earns one more look
    /// a few days later; Settings → Music provider can change it any time.
    @State private var appleMusicPrompt = AppleMusicPrompt.load()
    @State private var mapWidth: Double = 1
    /// The heading the compass needle reads, live during a rotation.
    @State private var liveCamera = MapLiveCamera()
    /// Bumped when the compass tap lands, so the area rustles once.
    @State private var rustleBurst = 0
    /// The settled camera's region, for mounting only the rustle patches on
    /// screen. Not updated mid-gesture, so a pan re-renders nothing.
    @State private var settledRegion: MKCoordinateRegion?

    /// Marker size in points; seeds closer together than this on screen merge.
    private static let clusterRadiusPoints: Double = 46

    private var clusters: [SeedCluster] {
        SeedClustering.cluster(model.visibleSeeds,
                               thresholdMeters: Self.clusterRadiusPoints * metersPerPoint)
    }

    private var leavingClusters: [SeedCluster] {
        SeedClustering.cluster(model.markerBeats.leaving,
                               thresholdMeters: Self.clusterRadiusPoints * metersPerPoint)
    }

    /// The marker of the seed open in the player, or of the stack open in its sheet.
    /// A seed only playing in the pill is not selected: tapping the map collapses
    /// the card to the pill, and that is what shrinks its marker back.
    private func isSelected(_ cluster: SeedCluster) -> Bool {
        cluster.isSelected(openStackID: selectedCluster?.id,
                           mysterySeedID: mysterySeed?.id,
                           playerSeedID: model.seedPlayer.detent > .pill ? model.seedPlayer.seed?.id : nil)
    }

    var body: some View {
        Map(position: $camera, interactionModes: [.pan, .zoom, .rotate, .pitch]) {
            if model.settings.mapLook == .custom {
                MapWash(tint: model.settings.mapTint, scheme: colorScheme)
            }

            if let user = model.location.currentCoordinate {
                // One ring: reveal and collect (owner, 0.3.0).
                MapCircle(center: user, radius: GameRules.revealRadius)
                    .foregroundStyle(Color.accentColor.opacity(0.06))
                    .stroke(Color.accentColor.opacity(0.35), lineWidth: 1.5)
                    // Above the custom look's wash, which tinted it at the same level.
                    .mapOverlayLevel(level: .aboveLabels)

                Annotation("", coordinate: user, anchor: .center) {
                    UserDotView()
                }
                .annotationTitles(.hidden)
            }

            #if DEBUG
            if let held = model.heldSeed {
                Annotation("", coordinate: held.coordinate, anchor: MarkerGeometry.mapAnchorUnit) {
                    HeldSeedMarker(held: held) { Task { await model.plantHeldSeed() } }
                        .padding(MarkerGeometry.mapOverhang)
                }
                .annotationTitles(.hidden)
            }
            #endif

            // Under the markers: decoration, never in the way of a tap.
            ForEach(rustlePatches) { patch in
                Annotation("", coordinate: patch.area.center, anchor: .center) {
                    RustleAreaView(zoom: Rustle.Zoom(spanMeters: metersPerPoint * mapWidth),
                                   radiusPoints: patch.area.radiusMeters / max(metersPerPoint, 0.01),
                                   isCovered: isMapCovered, camera: liveCamera,
                                   burst: patch.isNearest ? rustleBurst : 0,
                                   animates: patch.animates, isNearest: patch.isNearest)
                }
                .annotationTitles(.hidden)
            }

            // Seeds gone from the data, sinking or fading out where they were.
            ForEach(leavingClusters) { cluster in
                Annotation("", coordinate: cluster.coordinate, anchor: MarkerGeometry.mapAnchorUnit) {
                    MapSeedMarker(model: model, cluster: cluster).allowsHitTesting(false)
                }
                .annotationTitles(.hidden)
            }

            // The selected marker is declared last so it draws above its neighbours.
            ForEach(clusters.sorted { !isSelected($0) && isSelected($1) }) { cluster in
                Annotation("", coordinate: cluster.coordinate, anchor: MarkerGeometry.mapAnchorUnit) {
                    MapSeedMarker(model: model, cluster: cluster, isSelected: isSelected(cluster))
                    .onTapGesture {
                        if cluster.isSingle {
                            open(cluster.representative)
                        } else {
                            selectedCluster = cluster
                        }
                    }
                }
                .annotationTitles(.hidden)
            }
        }
        .mapStyle(model.settings.mapLook.style(elevation: .realistic))
        .mapControlVisibility(.hidden)
        .ignoresSafeArea(edges: .bottom)
        // Tapping the map dismisses an open seed; panning, zooming and rotating
        // leave it alone.
        //
        // `simultaneousGesture` rather than `onTapGesture`: the latter competes
        // with MapKit's own recognisers and has to wait for them to fail before
        // it can fire, which is what made the first tap do nothing and the
        // second one work. Running alongside them, it fires immediately.
        //
        // A `TapGesture` still needs a press with no meaningful movement, so a
        // drag never triggers it — the pan/zoom distinction comes for free.
        //
        // Seed markers are buttons, so a tap on one is consumed before it
        // reaches here and still opens that seed.
        .simultaneousGesture(
            TapGesture().onEnded {
                guard model.seedPlayer.detent > .pill else { return }
                withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                    model.seedPlayer.closeSeed(isPlaying: model.player.isPlaying || model.appleMusicTrack != nil)
                }
            })
        .onGeometryChange(for: CGSize.self) { $0.size } action: {
            mapHeight = $0.height
            mapWidth = $0.width
        }
        // Every frame of a pan, pinch or turn, but only the compass needle
        // reads what this writes (see `MapLiveCamera`).
        .onMapCameraChange(frequency: .continuous) { context in
            liveCamera.cameraMoved(heading: context.camera.heading)
        }
        .onMapCameraChange(frequency: .onEnd) { context in
            liveCamera.cameraSettled(heading: context.camera.heading)
            // One degree of latitude is ~111 km anywhere on Earth, which is
            // accurate enough to decide whether two markers would collide.
            let metresTall = context.region.span.latitudeDelta * 111_000
            metersPerPoint = mapHeight > 0 ? metresTall / mapHeight : 1
            settledRegion = context.region
            guard hasPlacedCamera else { return }
            cameraDistance = context.camera.distance
            cameraPitch = context.camera.pitch
            cameraHeading = context.camera.heading
            cameraCenter = context.camera.centerCoordinate
            // Saved only when the camera settles, so a pinch does not write
            // settings every frame. Unchanged values are skipped so a follow
            // step does not re-encode settings for nothing.
            let saved = SavedMapCamera(pitch: cameraPitch, heading: cameraHeading,
                                       distance: cameraDistance).clamped
            if model.settings.mapCamera != saved { model.settings.mapCamera = saved }
        }
        // Following stops the moment a finger pans the map, as in Apple Maps.
        // It used to stop when the settled camera was more than 40m from the
        // user, which also fired on Meadow's own follow animations whenever a
        // location fix jumped, so tapping the button often seemed to do
        // nothing. A real drag is the only signal that means "let me look
        // elsewhere"; pinches and rotations keep following.
        //
        // Distance zero so the touch is known from the first point: while a
        // finger is down no fix moves the camera (`MapFollow`). Fixes used to
        // animate it under the finger, which cancelled the pan before it
        // reached the threshold, so during a simulated walk the map would
        // not let go for seconds.
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { drag in
                    follow.touchMoved(distance: hypot(drag.translation.width, drag.translation.height))
                }
                // `@GestureState` resets when MapKit cancels the touch too,
                // which `onEnded` never hears about.
                .updating($isTouchingMap) { _, touching, _ in touching = true })
        .onChange(of: isTouchingMap) { _, touching in
            if !touching { follow.touchEnded() }
        }
        // The camera shape comes back from the last session; the centre is
        // always where the person is now (see `SavedMapCamera`).
        .onAppear {
            let saved = (model.settings.mapCamera ?? .standard).clamped
            cameraPitch = saved.pitch
            cameraHeading = saved.heading
            cameraDistance = saved.distance
            #if DEBUG
            if let heading = Autopilot.compassHeading { cameraHeading = heading }
            #endif
            if let user = model.location.currentCoordinate {
                camera = .camera(MapCamera(centerCoordinate: user, distance: saved.distance,
                                           heading: saved.heading, pitch: saved.pitch))
                hasPlacedCamera = true
            }
        }
        .onChange(of: model.location.currentCoordinate) { _, newValue in
            guard let coordinate = newValue else { return }
            if follow.followsFix {
                // Never longer than the gap between fixes, so one move ends
                // before the next starts.
                withAnimation(.easeInOut(duration: min(0.4, model.location.walkPace.interval))) {
                    camera = .camera(MapCamera(centerCoordinate: coordinate,
                                               distance: cameraDistance,
                                               heading: cameraHeading,
                                               pitch: cameraPitch))
                }
                hasPlacedCamera = true
            }
        }
        #if DEBUG
        .onReceive(NotificationCenter.default.publisher(for: Autopilot.orbit)) { _ in
            guard Autopilot.scene == .reel, !model.settings.usesMeadowServer,
                  let center = model.location.currentCoordinate else { return }
            follow.stop()
            withAnimation(.easeInOut(duration: 1.15)) {
                camera = .camera(MapCamera(centerCoordinate: center, distance: 650, heading: 24, pitch: 38))
            }
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(1.25))
                guard !Task.isCancelled else { return }
                withAnimation(.easeInOut(duration: 1.05)) {
                    camera = .camera(MapCamera(centerCoordinate: center, distance: 920, heading: 0, pitch: 0))
                }
            }
        }
        #endif
        // Everything lives in the top bar now: the seed player owns the bottom
        // of this screen, and it kept covering whatever was down there.
        .overlay(alignment: .top) { topBar }
        // No seed sheet here any more — a tap hands the seed to the player,
        // which opens over the map instead of covering it.
        .sheet(item: $selectedCluster, onDismiss: {
            if let pendingSeed {
                open(pendingSeed)
                self.pendingSeed = nil
            }
        }) { cluster in
            SeedStackSheet(seeds: cluster.seeds) { seed in
                pendingSeed = seed
                selectedCluster = nil
            }
            .presentationDetents([.medium, .large])
        }
        // A mystery opens its card, never the player: there is no song to play.
        .sheet(item: $mysterySeed) { seed in
            MysterySeedCard(seed: seed)
                .presentationDetents([.height(220)])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showAppleMusic) {
            AppleMusicImportSheet()
        }
        // The latest few, over the map rather than instead of it: a glance,
        // with "See all" for the rest. No background of its own, so the
        // partial detent gets the system's Liquid Glass, as Quests does.
        .sheet(isPresented: $showInbox) {
            NotificationInboxView(limit: 5)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .task {
            await model.notifications.refreshUnreadCount()
            #if DEBUG
            if Autopilot.scene == .compass, ProcessInfo.processInfo.environment["MEADOW_COMPASS_TAP"] != nil {
                try? await Task.sleep(for: .seconds(4))
                compassTapped()
            }
            // `MEADOW_COMPASS_SPIN=1`: turns the map through north both ways,
            // slow and fast, so a recording shows the needle following.
            if Autopilot.scene == .compass, ProcessInfo.processInfo.environment["MEADOW_COMPASS_SPIN"] != nil {
                try? await Task.sleep(for: .seconds(3))
                follow.stop()
                for (heading, seconds) in [(90.0, 2.0), (200, 1.5), (330, 1.5), (420, 1.2), (300, 0.8),
                                           (-30, 2.5), (60, 1.0), (0, 1.5)] {
                    guard let center = model.location.currentCoordinate else { break }
                    withAnimation(.linear(duration: seconds)) {
                        camera = .camera(MapCamera(centerCoordinate: center, distance: cameraDistance,
                                                   heading: heading, pitch: cameraPitch))
                    }
                    try? await Task.sleep(for: .seconds(seconds + 0.3))
                }
            }
            if Autopilot.scene == .inbox {
                try? await Task.sleep(for: .seconds(3))
                showInbox = true
            }
            if Autopilot.scene == .quests {
                try? await Task.sleep(for: .seconds(2))
                showQuests = Autopilot.questsFrame?.opensSheet ?? true
                if Autopilot.questsFrame == .explore {
                    model.quests.toast = QuestToast(title: "Forager complete", subtitle: "Claim 60 XP in Quests",
                                                    questID: "collect-5")
                }
            }
            #endif
        }
        .sheet(isPresented: $showQuests) {
            QuestsView()
                .presentationDetents(Self.questDetents)
                .presentationBackground(Meadow.Quest.sheet)
                // A swipe up grows the sheet before it scrolls the board.
                .presentationContentInteraction(.resizes)
                .presentationBackgroundInteraction(.enabled(upThrough: .medium))
                .presentationDragIndicator(.visible)
        }
    }

    // MARK: - Top bar

    private var topBar: some View {
        VStack(alignment: .leading, spacing: 8) {
            // The toast slot rides under the buttons in the same stack, so a
            // toast pushes the cards below it down instead of covering them.
            VStack(spacing: 0) {
                GlassEffectContainer(spacing: 8) {
                    // The compass hangs under Locate (board 03); the row
                    // stays centred on the buttons, not on that column.
                    HStack(alignment: .topBarRow, spacing: 8) {
                        // Through to your own profile. It was decoration before,
                        // which is a 32pt circle of your own face that does nothing
                        // when tapped.
                        Button { model.selectedTab = .profile } label: {
                            AvatarView(profile: model.me, size: 32).padding(4)
                        }
                        .buttonStyle(.plain)
                        .glassEffect(.regular, in: .circle)
                        .accessibilityLabel("Your profile")

                        Spacer(minLength: 0)

                        inboxButton

                        CollectSessionButton()

                        toolsMenu

                        if model.showsPaidFeatures {
                            appleMusicButton
                        }

                        questsButton

                        VStack(spacing: 8) {
                            locateButton
                            seedCompass
                        }
                        .alignmentGuide(.topBarRow) { _ in 22 }
                    }
                    // Fixed-size circles: at accessibility sizes the glyphs
                    // grew out of them and over each other. Every button
                    // carries a label, so VoiceOver and Large Content still
                    // read them.
                    .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                }
                // Above the glass, not in it: inside the container the
                // neighbouring glass drew over the badge and clipped it.
                .overlayPreferenceValue(QuestsBadgeAnchor.self) { anchor in
                    GeometryReader { proxy in
                        if let anchor, questsReady > 0 {
                            let rect = proxy[anchor]
                            QuestsReadyBadge(count: questsReady)
                                .position(x: rect.maxX - 3, y: rect.minY + 3)
                                .transition(.scale.combined(with: .opacity))
                        }
                    }
                    .animation(.bouncy, value: questsReady)
                }
                ToastSlot(top: 8)
                questToast
            }
            .animation(.bouncy, value: model.quests.toast)
            // The slot has no height, so its toasts hang over the cards below;
            // without this the Apple Music card, a later sibling, drew over them.
            .zIndex(1)

            // Was bottom-leading, where the seed player kept covering it.
            if let remaining = model.remainingDropsThisWeek {
                dropsRemainingPill(remaining)
            }

            if appleMusicPrompt.isShown(featureOn: model.appleMusicInPlayerShown != .off) {
                appleMusicExplainer
            }
        }
        .padding(.horizontal, 16)
    }

    /// The one-time offer to show the Music app in the player. Up here with the
    /// rest of the map's chrome, since the player owns the bottom of the screen.
    private var appleMusicExplainer: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "music.note")
                .font(.title3)
                .foregroundStyle(Color.accentColor)
            VStack(alignment: .leading, spacing: 8) {
                Text("Listening in Apple Music?")
                    .font(.subheadline.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                Text("Meadow can show the song in its player and let you plant it right here. You can change this in Settings.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Show What I'm Playing") {
                    appleMusicPrompt.accept()
                    appleMusicPrompt.save()
                    Task { await model.setShowsAppleMusic(true) }
                }
                .buttonStyle(.glassProminent)
                .controlSize(.small)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button("Not now", systemImage: "xmark") {
                appleMusicPrompt.dismiss()
                appleMusicPrompt.save()
                model.analytics.log(.appleMusicResult, ["choice": .string("not_now")])
            }
                .labelStyle(.iconOnly)
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                // The glyph is 13pt; the target is padded to the 44pt minimum
                // without moving it. Taps on the drawn X kept missing.
                .contentShape(.rect.inset(by: -16))
        }
        .padding(14)
        .glassEffect(.regular, in: .rect(cornerRadius: 20))
        // Over the map, not in a scroll view: past this size the card would
        // cover the whole screen and its button would truncate.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    /// Everything that changes how the map *looks*, in one menu.
    ///
    /// Four separate glass circles for style, tilt, genre and the walk
    /// simulator left no room for the control people actually reach for, which
    /// is recentring. A native `Menu` nests, so genre keeps its own submenu
    /// rather than being flattened into the same list.
    private var toolsMenu: some View {
        Menu {
            Picker(selection: mapLookSelection) {
                ForEach(MapLook.allCases) { look in
                    Label(look.title, systemImage: look.symbol).tag(look)
                }
            } label: {
                Label("Map style", systemImage: "map")
            }
            .pickerStyle(.menu)

            if model.settings.mapLook == .custom {
                // At accessibility sizes the palette shows three of five chips;
                // see `MapColourSheet`. Capping the Picker's `dynamicTypeSize`
                // does not reach the UIKit menu that draws it.
                if dynamicTypeSize.isAccessibilitySize {
                    Button("Map colour", systemImage: "paintpalette") { showMapColours = true }
                } else {
                    Picker(selection: mapTintSelection) {
                        ForEach(MapTint.allCases) { tint in
                            Label(tint.name(in: colorScheme), systemImage: "circle.fill")
                                .tint(tint.chip(in: colorScheme))
                                .tag(tint)
                        }
                    } label: {
                        Label("Map colour", systemImage: "paintpalette")
                    }
                    .pickerStyle(.palette)
                }
            }

            Button {
                setPitch(is3D ? 0 : Self.tiltedPitch)
            } label: {
                Label(is3D ? "Flatten to 2D" : "Tilt to 3D",
                      systemImage: is3D ? "view.2d" : "view.3d")
            }

            if !model.nearbyGenres.isEmpty {
                Menu {
                    Button {
                        model.activeGenreFilter = nil
                    } label: {
                        if model.activeGenreFilter == nil {
                            Label("All genres", systemImage: "checkmark")
                        } else {
                            Text("All genres")
                        }
                    }
                    Divider()
                    ForEach(model.nearbyGenres, id: \.self) { genre in
                        Button {
                            model.activeGenreFilter = genre
                            model.analytics.log(.genreFilterUsed)
                        } label: {
                            if model.activeGenreFilter == genre {
                                Label(genre, systemImage: "checkmark")
                            } else {
                                Text(genre)
                            }
                        }
                    }
                } label: {
                    Label(model.activeGenreFilter ?? "Filter by genre",
                          systemImage: "line.3.horizontal.decrease")
                }
            }

            // Here as well as in Settings: people looked for it on the map,
            // not three screens deep in Profile.
            if model.canAutoPlant {
                Toggle(isOn: autoPlantSelection) {
                    Label("Auto-plant", systemImage: "music.note")
                }
            }

            #if DEBUG
            if FeatureFlags.simulateWalk {
            Divider()
            Toggle(isOn: Binding(get: { model.settings.multiRustle }, set: { model.setMultiRustle($0) })) {
                Label("Rustle every area", systemImage: "leaf")
            }
            Button {
                if model.location.isSimulating {
                    model.location.stopSimulation()
                } else {
                    model.location.startSimulation()
                    follow.locate()
                }
            } label: {
                Label(model.location.isSimulating ? "Stop simulated walk" : "Simulate a walk",
                      systemImage: model.location.isSimulating ? "figure.walk.motion" : "testtube.2")
            }
            if model.location.isSimulating {
                Button { showWalkPace = true } label: {
                    Label("Walk speed", systemImage: "speedometer")
                    Text(WalkPaceSheet.speedText(model.location.walkPace))
                }
            }
            }
            #endif
        } label: {
            ExploreGlyph.mapTools
                .frame(width: 40, height: 40)
                // A genre filter is on: a leaf-green dot where the unread
                // badges sit, rather than tinting the circle.
                .overlay(alignment: .topTrailing) {
                    if model.activeGenreFilter != nil {
                        Circle()
                            .fill(Meadow.accent)
                            .frame(width: 10, height: 10)
                            .overlay(Circle().stroke(.background, lineWidth: 1.5))
                            .offset(x: 1, y: -1)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
        }
        .glassEffect(.regular, in: .circle)
        .accessibilityLabel("Map tools")
        .accessibilityValue(model.activeGenreFilter == nil ? "" : "Genre filter on")
        .sheet(isPresented: $showMapColours) {
            MapColourSheet(selection: mapTintSelection)
                .presentationDetents([.large])
        }
        #if DEBUG
        .sheet(isPresented: $showWalkPace) {
            WalkPaceSheet()
                .presentationDetents([.medium])
                .presentationBackgroundInteraction(.enabled)
        }
        #endif
        .sheet(isPresented: $showNoPlantZone) {
            NavigationStack {
                NoPlantZoneView()
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { showNoPlantZone = false }
                        }
                    }
            }
        }
    }

    /// The same switch as Settings → Auto-plant, with the same path on: the
    /// Music app permission, notifications, then Home the first time.
    private var autoPlantSelection: Binding<Bool> {
        Binding {
            model.settings.autoPlant && model.appleMusicInPlayerShown != .off
        } set: { enabled in
            Task {
                // Settings greys the switch out while the player setting is
                // Off; here there is no Apple Music section beside it, so
                // turning it on asks for Music the way the map's card does.
                if enabled, model.appleMusicInPlayerShown == .off {
                    await model.setShowsAppleMusic(true)
                    // Refused: the toast from that call says why; stay off.
                    guard model.appleMusicInPlayerShown != .off else { return }
                }
                await model.setAutoPlant(enabled)
                if enabled, model.settings.autoPlant, model.settings.autoPlantHome == nil { showNoPlantZone = true }
            }
        }
    }

    /// `Picker` wants a plain binding; `settings` is a struct behind a `didSet`.
    private var mapLookSelection: Binding<MapLook> {
        Binding { model.settings.mapLook } set: { model.settings.mapLook = $0 }
    }

    private var mapTintSelection: Binding<MapTint> {
        Binding { model.settings.mapTint } set: { model.settings.mapTint = $0 }
    }

    /// What happened to your seeds and posts, without leaving the map.
    private var inboxButton: some View {
        let unread = model.notifications.unreadCount

        return Button {
            showInbox = true
        } label: {
            ExploreGlyph.inbox
                .frame(width: 40, height: 40)
                .overlay(alignment: .topTrailing) {
                    if unread > 0 {
                        Text(unread, format: .number)
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Color.accentColor, in: Capsule())
                            .offset(x: 6, y: -4)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
        }
        .glassEffect(.regular, in: .circle)
        .accessibilityLabel(unread > 0 ? "Activity, \(unread) unread" : "Activity")
        .animation(.bouncy, value: unread)
    }

    /// Quests live here rather than in the tab bar — they're a thing you do
    /// while you're out walking, not a destination.
    private var questsReady: Int {
        #if DEBUG
        // `MEADOW_QUESTS_READY=<n>` forces the badge, for checking big counts.
        if let forced = ProcessInfo.processInfo.environment["MEADOW_QUESTS_READY"].flatMap(Int.init) { return forced }
        #endif
        return model.quests.readyCount
    }

    private var questsProgress: Double {
        #if DEBUG
        if let forced = ProcessInfo.processInfo.environment["MEADOW_QUESTS_PROGRESS"].flatMap(Double.init) { return forced }
        #endif
        return model.quests.board?.progress.level.fraction ?? 0
    }

    private var questsButton: some View {
        QuestsButton(progress: questsProgress, ready: questsReady) {
            showQuests = true
            model.analytics.log(.questsOpened)
        }
    }

    /// The design's frames are the large detent; the autopilot opens there.
    private static var questDetents: Set<PresentationDetent> {
        #if DEBUG
        if Autopilot.questsFrame != nil { return [.large] }
        #endif
        return [.medium, .large]
    }

    @ViewBuilder private var questToast: some View {
        if let toast = model.quests.toast {
            QuestToastView(toast: toast) {
                model.quests.scrollTarget = toast.questID
                model.quests.toast = nil
                showQuests = true
            } dismiss: {
                if model.quests.toast?.id == toast.id { model.quests.toast = nil }
            }
            .padding(.top, 8)
            .frame(maxWidth: .infinity)
            .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
        }
    }

    // MARK: - Locate button

    /// The leaf button used to expand a cluster of map controls; those now live
    /// in the top bar, so the primary action here is simply "take me back".
    private var locateButton: some View {
        Button(action: locateTapped) {
            // Following: the arrow itself turns leaf green, on the same
            // glass (Figma 802:40883), rather than tinting the circle.
            Group { isFollowing ? ExploreGlyph.following : ExploreGlyph.locate }
                .id(isFollowing)
                .transition(.opacity.combined(with: .scale(scale: 0.85)))
                .frame(width: 44, height: 44)
                // A plain button hit-tests only the drawn glyph, so taps on
                // the glass around the arrow went to the map instead.
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .animation(reduceMotion ? .easeInOut(duration: 0.2) : .bouncy(duration: 0.3), value: isFollowing)
        .glassEffect(.regular, in: .circle)
        .accessibilityLabel("Follow my location")
        .accessibilityValue(isFollowing ? "On" : "Off")
        .accessibilityIdentifier("explore.locate")
    }

    // MARK: - Seed compass

    private var seedCompass: some View {
        let state = model.seedCompass
        return SeedCompassButton(state: state, camera: liveCamera, action: compassTapped)
            .onChange(of: state) { _, new in showCompassIntroIfNeeded(new) }
            .onAppear { showCompassIntroIfNeeded(state) }
    }

    /// The rustle patches to mount: on screen, apart, at most
    /// `RustlePatches.maxAnimating` gusting. One, the nearest, with the
    /// experiment off.
    /// A seed you can see opens in the player; a mystery opens its card.
    private func open(_ seed: Seed) {
        if model.visibility(of: seed).isRevealed {
            model.open(seed)
        } else {
            mysterySeed = seed
        }
    }

    private var rustlePatches: [RustlePatches.Patch] {
        RustlePatches.patches(model.rustleAreas, nearest: model.rustleArea, region: settledRegion,
                              metersPerPoint: metersPerPoint)
    }

    /// A sheet, the open player or a menu is over the map: the rustle waits.
    private var isMapCovered: Bool {
        selectedCluster != nil || showQuests || showAppleMusic || showMapColours || showInbox
            || model.seedPlayer.detent > .pill
    }

    private func compassTapped() {
        switch model.seedCompass {
        case .inRange(let seed):
            model.open(seed)
        case .locationOff:
            if model.location.authorizationStatus == .notDetermined {
                model.location.requestPermission()
            } else if let url = URL(string: UIApplication.openSettingsURLString) {
                UIApplication.shared.open(url)
            }
        case .noSeeds:
            locateTapped()
            model.toasts.show("No seeds nearby yet. Plant the first one")
        case .searching:
            locateTapped()
        case .pointing(let nearest):
            frameNearest(nearest)
        }
    }

    /// Eases to show you and the seed's area together (board 03, Tap), keeps
    /// heading and pitch, stops following, and the area rustles on arrival.
    private func frameNearest(_ nearest: NearestSeed) {
        guard let user = model.location.currentCoordinate else { return }
        let target = nearest.area?.center ?? SeedCompass.coarseTarget(from: user, nearest: nearest)
        let framing = SeedCompass.framing(user: user, target: target, radius: nearest.area?.radiusMeters ?? 0,
                                          heading: cameraHeading, viewSize: CGSize(width: mapWidth, height: mapHeight),
                                          padding: 60, currentDistance: cameraDistance, metersPerPoint: metersPerPoint)
        follow.stop()
        let camera = MapCamera(centerCoordinate: framing.center, distance: framing.distance,
                               heading: cameraHeading, pitch: cameraPitch)
        if reduceMotion {
            self.camera = .camera(camera)
        } else {
            withAnimation(.easeInOut(duration: 0.6)) { self.camera = .camera(camera) }
        }
        if nearest.area != nil {
            model.toasts.show("A seed is somewhere in here", duration: 2.5)
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(reduceMotion ? 0.05 : 0.6))
                rustleBurst += 1
            }
        }
    }

    /// Once per account, the first time the compass has somewhere to point.
    private func showCompassIntroIfNeeded(_ state: SeedCompass.State) {
        guard case .pointing = state, SeedCompassIntro.shouldShow(for: model.me?.id) else { return }
        SeedCompassIntro.markShown(for: model.me?.id)
        model.toasts.show(SeedCompassIntro.text, symbol: "location.north.line")
    }

    /// Follows wherever the app thinks you are, the simulated walk included.
    /// It used to stop the simulator and jump to the real fix.
    private func locateTapped() {
        follow.locate()
        // Keeps the zoom, tilt and heading the person chose; it used to
        // reset the zoom to 900m on every tap.
        if let user = model.location.currentCoordinate {
            withAnimation(.easeInOut) {
                camera = .camera(MapCamera(centerCoordinate: user,
                                           distance: cameraDistance,
                                           heading: cameraHeading,
                                           pitch: cameraPitch))
            }
        }
    }

    /// Import to Apple Music (paid): the one button in Apple Music's own
    /// colours, its app icon's red gradient with a white glyph (Figma 802:42620).
    private var appleMusicButton: some View {
        Button { showAppleMusic = true } label: {
            ExploreGlyph.appleMusic
                .frame(width: 40, height: 40)
                .background(
                    LinearGradient(colors: [Color(red: 0.914, green: 0.404, blue: 0.467),
                                            Color(red: 0.902, green: 0.243, blue: 0.271)],
                                   startPoint: .top, endPoint: .bottom),
                    in: .circle)
                .shadow(color: .black.opacity(0.12), radius: 4, y: 4)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Import to Apple Music")
    }

    /// Pitch the two-finger gesture settles on when tilting via the button.
    private static let tiltedPitch: Double = 60

    private var is3D: Bool { cameraPitch > 1 }

    private func setPitch(_ pitch: Double) {
        guard let center = cameraCenter ?? model.location.currentCoordinate else { return }
        cameraPitch = pitch
        withAnimation(.easeInOut(duration: 0.45)) {
            camera = .camera(MapCamera(centerCoordinate: center,
                                       distance: cameraDistance,
                                       heading: cameraHeading,
                                       pitch: pitch))
        }
    }

    // MARK: - Weekly drops pill

    private func dropsRemainingPill(_ remaining: Int) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "leaf.circle")
                .foregroundStyle(Color.accentColor)
            Text("\(remaining) drops left")
                .font(.caption.weight(.semibold))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .glassEffect()
    }
}

private extension VerticalAlignment {
    private enum TopBarRow: AlignmentID {
        static func defaultValue(in context: ViewDimensions) -> CGFloat { context[VerticalAlignment.center] }
    }

    /// The middle of the top bar's row of buttons.
    static let topBarRow = VerticalAlignment(TopBarRow.self)
}

/// Pulsing blue "you are here" dot.
struct UserDotView: View {
    @State private var pulsing = false

    var body: some View {
        ZStack {
            Circle()
                .fill(Color.blue.opacity(0.25))
                .frame(width: 44, height: 44)
                .scaleEffect(pulsing ? 1.25 : 0.8)
                .opacity(pulsing ? 0.2 : 0.6)
                .animation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true), value: pulsing)
            Circle()
                .fill(Color.blue)
                .frame(width: 16, height: 16)
                .overlay(Circle().stroke(.white, lineWidth: 3))
                .shadow(radius: 3)
        }
        .onAppear { pulsing = true }
    }
}
