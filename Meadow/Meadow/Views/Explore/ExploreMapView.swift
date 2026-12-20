import SwiftUI
import MapKit

/// The exploration map — Meadow's home screen. Beyond 500 m seeds only
/// rustle; inside it they are mysteries at their real spots; inside the
/// blue 50 m ring they reveal for good and can be collected (`MysteryFunnel`).
struct ExploreMapView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.scenePhase) private var scenePhase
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
    /// Where the blue dot and its ring are drawn. Glides from fix to fix
    /// (`UserMarkerGlide`) and is only ever drawn: planting, collecting and
    /// the camera's own checks read `model.location`.
    @State private var userDot: CLLocationCoordinate2D?
    @State private var glide = UserMarkerGlide()
    /// Where the recenter flight in progress is headed (`MapFollow.flight`).
    @State private var flightTarget: CLLocationCoordinate2D?
    /// The latest follow glide, played by `mapCameraKeyframeAnimator`.
    @State private var followStep = FollowStep()
    /// The dot's latest glide, played by a clock in its annotation.
    @State private var dotGlide = DotGlide()
    /// The reveal ring's centre: the fix, reached with MapKit's own move.
    @State private var ringCenter: CLLocationCoordinate2D?
    /// Metres to points at the camera's last rest, for `dotGlide`'s start.
    @State private var groundToScreen: GroundToScreen?
    /// The camera's shape as a finger leaves it, adopted at the next fix or
    /// Locate. Not observed: written every frame of a pinch, it must not
    /// re-render the map.
    @State private var liveShape = MapLiveShape()
    /// A tilt from the menu is easing until then; follow steps wait, or the
    /// step would start from a half-tilted camera and hold it there.
    @State private var shapingUntil = Date.distantPast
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
        // Your own far seeds only around the screen (`OwnSeedsOnMap`).
        SeedClustering.cluster(OwnSeedsOnMap.drawable(model.visibleSeeds, user: model.location.currentCoordinate,
                                                      region: settledRegion),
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
        // The reader measures how metres on the ground map to screen points
        // (`GroundToScreen`), for the dot's glide.
        MapReader { proxy in
        Map(position: $camera, interactionModes: [.pan, .zoom, .rotate, .pitch]) {
            if model.settings.mapLook == .custom {
                MapWash(tint: model.settings.mapTint, scheme: colorScheme)
            }

            // The annotation sits on the fix; the dot inside it glides there
            // from where it was drawn (`DotGlide`), as a SwiftUI offset, so
            // only the dot moves each frame and no seed marker is rebuilt.
            // MapKit itself ignores the duration of an animated coordinate
            // and runs its own ~0.3 s move, which put the dot ahead of the
            // following camera. The ring takes MapKit's short move to the
            // fix (`ringCenter`), so it slides rather than jumps.
            if let user = userDot {
                // One ring: reveal and collect (owner, 0.3.0).
                MapCircle(center: ringCenter ?? user, radius: GameRules.revealRadius)
                    .foregroundStyle(Color.accentColor.opacity(0.06))
                    .stroke(Color.accentColor.opacity(0.35), lineWidth: 1.5)
                    // Above the custom look's wash, which tinted it at the same level.
                    .mapOverlayLevel(level: .aboveLabels)

                Annotation("", coordinate: user, anchor: .center) {
                    // Timed from the clock, not from a trigger: MapKit may
                    // rebuild an annotation's view when its coordinate
                    // changes, which would drop a trigger-started animation.
                    TimelineView(DotGlide.Frames(glide: dotGlide)) { context in
                        UserDotView().offset(dotGlide.offset(at: context.date))
                    }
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
        // The follow glide: only the centre moves, so the zoom, tilt and
        // heading the camera has stay as they are. A finger on the map
        // cancels it, as MapKit cancels any camera animation.
        .mapCameraKeyframeAnimator(trigger: followStep) { start in
            KeyframeTrack(\MapCamera.centerCoordinate) {
                LinearKeyframe(followStep.center ?? start.centerCoordinate, duration: followStep.seconds)
            }
        }
        // `MapProxy.convert` answers nil while the camera animates, which
        // while following is always, so the scale is measured when it rests.
        .onMapCameraChange(frequency: .onEnd) { context in
            groundToScreen = GroundToScreen(center: context.camera.centerCoordinate, proxy: proxy) ?? groundToScreen
            liveShape.clear()
        }
        // Under a finger: a glide's offset is in screen points from its
        // start, so a pinch or turn would pull the dot off its track; it goes
        // straight to the fix instead. The new zoom, tilt and heading are
        // kept for the next follow step, since back-to-back glides rarely
        // let the camera settle.
        .onMapCameraChange(frequency: .continuous) { context in
            guard isTouchingMap else { return }
            if dotGlide.seconds > 0 { dotGlide = DotGlide() }
            liveShape.record(context.camera,
                             scale: GroundToScreen(center: context.camera.centerCoordinate, proxy: proxy))
        }
        .onChange(of: model.location.currentCoordinate) { _, newValue in
            guard let coordinate = newValue else {
                glide.reset()
                userDot = nil; ringCenter = nil
                return
            }
            let move = glide.fix(coordinate, at: .now, reduceMotion: reduceMotion)
            showDot(at: coordinate, move, proxy: proxy)
            if follow.followsFix { followCamera(to: coordinate, move: move) }
        }
        }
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
            // A recenter flight ends when the camera settles on its target,
            // or wherever it stopped if a finger caught it on the way. Caught
            // up after the camera below is adopted, so it starts from there.
            let landed = flightTarget.map { target in
                follow.cameraSettled(nearTarget: UserMarkerGlide.metres(from: context.camera.centerCoordinate, to: target)
                                     <= RecenterFlight.landingTolerance)
            } ?? false
            defer { if landed { flightEnded() } }
            // Mid-flight the camera is wherever MapKit's arc has it, which
            // is no zoom the person chose; a settle then is the move the
            // flight cut short.
            guard hasPlacedCamera, !follow.isFlying else { return }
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
                // Back on screen the dot starts where you are, not gliding
                // in from wherever it was when the map was left.
                glide.place(user, at: .now)
                dotGlide = DotGlide()
                userDot = user; ringCenter = user
                camera = .camera(MapCamera(centerCoordinate: user, distance: saved.distance,
                                           heading: saved.heading, pitch: saved.pitch))
                cameraCenter = user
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
                .environment(\.openFullProfile) { id in
                    showInbox = false
                    model.openFullProfile(id)
                }
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        // Seeds others planted appear while the map is open: fetched again
        // when they are 20 s old, and at once on coming back to this tab or
        // to the app. Runs only while Explore is on screen and the app is
        // active (the task ends on either), never under a finger.
        .task(id: scenePhase == .active) {
            guard scenePhase == .active else { return }
            await model.refreshNearbyIfStale(olderThan: NearbyRefetch.returnAge)
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(NearbyRefetch.checkInterval))
                guard !Task.isCancelled else { return }
                guard NearbyRefetch.mayRefresh(touching: isTouchingMap, cameraSettled: liveCamera.isSettled,
                                               following: follow.isFollowing) else { continue }
                await model.refreshNearbyIfStale(olderThan: NearbyRefetch.refreshInterval)
            }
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

            // No Apple Music explainer card: a message before a permission
            // prompt that can be dismissed is what App Review 5.1.1(iv)
            // rejects. Settings → Apple Music turns it on, straight to iOS.
        }
        .padding(.horizontal, 16)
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
        if let user = model.location.currentCoordinate { fly(to: user) }
    }

    // MARK: - Following

    /// Moves the dot to a new fix: a straight glide over about the gap
    /// between fixes, or at once for a first fix, a big jump or Reduce Motion.
    ///
    /// The annotation jumps to the fix and, in the same update, the dot
    /// starts offset back to where it was drawn, then slides to zero. With
    /// the follow camera's linear track of the same length, the two cancel
    /// and the dot stays centred.
    private func showDot(at coordinate: CLLocationCoordinate2D, _ move: UserMarkerGlide.Move, proxy: MapProxy) {
        var start = CGSize.zero
        // Measured at the fix where the map answers (a tilted map scales
        // differently away from its centre), else the last measurement.
        if case .glide = move, let from = glide.from,
           let scale = GroundToScreen(center: coordinate, proxy: proxy) ?? liveShape.scale ?? groundToScreen {
            start = scale.points(from: coordinate, to: from)
        }
        var instant = Transaction()
        instant.disablesAnimations = true
        withTransaction(instant) {
            userDot = coordinate
            if move == .snap { ringCenter = coordinate }
            dotGlide = DotGlide(start: start, startedAt: .now, seconds: move.duration)
        }
        if case .glide(let seconds) = move {
            withAnimation(.linear(duration: seconds)) { ringCenter = coordinate }
        }
    }

    /// The camera keeps the person centred: the same linear glide as the
    /// dot, from the same moment, so the dot stays put while the map slides
    /// under it. A camera far from the fix (a jump, or one a pinch left
    /// mid-flight) flies instead, since short glides chained toward a far
    /// target are what crawled.
    private func followCamera(to coordinate: CLLocationCoordinate2D, move: UserMarkerGlide.Move) {
        let isFar = cameraCenter.map { UserMarkerGlide.metres(from: $0, to: coordinate) > UserMarkerGlide.snapDistance } ?? true
        guard hasPlacedCamera, !isFar else {
            fly(to: coordinate)
            return
        }
        guard Date.now >= shapingUntil else { return }
        adoptLiveShape()
        cameraCenter = coordinate
        let target = MapCameraPosition.camera(MapCamera(centerCoordinate: coordinate, distance: cameraDistance,
                                                        heading: cameraHeading, pitch: cameraPitch))
        switch move {
        case .glide(let seconds):
            // MapKit runs its own ~0.3 s move for an animated `camera`
            // change whatever duration it is given, so following came in
            // bursts. A keyframe track is played for the length asked.
            followStep = FollowStep(number: followStep.number + 1, center: coordinate, seconds: seconds)
        case .snap:
            // Reduce Motion or a first fix: the dot snapped, so the camera
            // does too, or the dot would jump off centre and the map slide
            // back under it.
            var instant = Transaction()
            instant.disablesAnimations = true
            withTransaction(instant) { camera = target }
        }
    }

    /// Takes the zoom, tilt and heading a finger left, if the camera has not
    /// settled since (a settle adopts them itself).
    private func adoptLiveShape() {
        guard let shape = liveShape.camera else { return }
        cameraDistance = shape.distance
        cameraHeading = shape.heading
        cameraPitch = shape.pitch
        if let scale = liveShape.scale { groundToScreen = scale }
        liveShape.clear()
    }

    /// One unbroken flight to `coordinate` that keeps the person's zoom,
    /// tilt and heading (it used to reset the zoom to 900 m on every tap).
    /// Fixes hold until it lands (`MapFollow.flight`), then the camera
    /// catches up with wherever the person walked meanwhile. A pan on the
    /// way cancels it and stops following, as before.
    private func fly(to coordinate: CLLocationCoordinate2D) {
        adoptLiveShape()
        // A second tap mid-flight: the flight already heads here and will
        // land itself. (cameraCenter is its target, so the shortcut below
        // would read 0 m and leave the flight with nothing to land it.)
        guard !follow.isFlying else { return }
        let metres = cameraCenter.map { UserMarkerGlide.metres(from: $0, to: coordinate) }
        // Already there (Locate tapped while centred): a flight to where the
        // camera is gets no landing settle and would hold fixes until the
        // timeout while the dot walked off centre. Follow as normal instead.
        if hasPlacedCamera, let metres, metres <= RecenterFlight.landingTolerance {
            follow.locate()
            flightTarget = nil
            followCamera(to: coordinate, move: reduceMotion ? .snap : .glide(0.5))
            return
        }
        let target = MapCameraPosition.camera(MapCamera(centerCoordinate: coordinate, distance: cameraDistance,
                                                        heading: cameraHeading, pitch: cameraPitch))
        cameraCenter = coordinate
        hasPlacedCamera = true
        guard !reduceMotion else {
            follow.locate()
            flightTarget = nil
            camera = target
            return
        }
        let id = follow.beginFlight()
        flightTarget = coordinate
        let seconds = RecenterFlight.duration(metres: metres)
        withAnimation(.easeInOut(duration: seconds)) { camera = target }
        // In case the landing settle never comes (MapKit ran long, or
        // another move took over): fixes must not stay held.
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(seconds + 1.5))
            guard follow.flight == id else { return }
            follow.landed(id)
            flightEnded()
        }
    }

    /// The flight is over: glide the rest of the way to the person, who may
    /// have walked on while it flew.
    private func flightEnded() {
        flightTarget = nil
        guard follow.followsFix, let user = model.location.currentCoordinate,
              let center = cameraCenter, UserMarkerGlide.metres(from: center, to: user) > 1 else { return }
        followCamera(to: user, move: reduceMotion ? .snap : .glide(0.5))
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
        adoptLiveShape()
        cameraPitch = pitch
        shapingUntil = .now.addingTimeInterval(0.45)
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

/// One follow glide of the camera: a new number starts it.
struct FollowStep: Equatable {
    var number = 0
    var center: CLLocationCoordinate2D?
    var seconds: TimeInterval = 0
}

/// How a short step on the ground near the centre shows on screen, as a
/// linear map from metres east and north to points. Measured through the
/// map, so it includes zoom, heading and tilt.
struct GroundToScreen: Equatable {
    static let metresPerDegree = 111_320.0

    var east: CGSize
    var north: CGSize

    init(east: CGSize, north: CGSize) {
        self.east = east
        self.north = north
    }

    init?(center: CLLocationCoordinate2D, proxy: MapProxy) {
        let probe = 10.0
        let eastPoint = CLLocationCoordinate2D(latitude: center.latitude, longitude: center.longitude
                                               + probe / (Self.metresPerDegree * cos(center.latitude * .pi / 180)))
        let northPoint = CLLocationCoordinate2D(latitude: center.latitude + probe / Self.metresPerDegree,
                                                longitude: center.longitude)
        guard let middle = proxy.convert(center, to: .local),
              let e = proxy.convert(eastPoint, to: .local),
              let n = proxy.convert(northPoint, to: .local) else { return nil }
        east = CGSize(width: (e.x - middle.x) / probe, height: (e.y - middle.y) / probe)
        north = CGSize(width: (n.x - middle.x) / probe, height: (n.y - middle.y) / probe)
    }

    /// The on-screen vector from `a` to `b`, nearby points.
    func points(from a: CLLocationCoordinate2D, to b: CLLocationCoordinate2D) -> CGSize {
        let metresNorth = (b.latitude - a.latitude) * Self.metresPerDegree
        let metresEast = (b.longitude - a.longitude) * Self.metresPerDegree * cos(a.latitude * .pi / 180)
        return CGSize(width: east.width * metresEast + north.width * metresNorth,
                      height: east.height * metresEast + north.height * metresNorth)
    }
}

/// One glide of the dot: from `start` points away from its annotation's
/// centre, linearly to the centre over `seconds` from `startedAt`.
struct DotGlide: Equatable {
    var start: CGSize = .zero
    var startedAt = Date.distantPast
    var seconds: TimeInterval = 0

    func offset(at date: Date) -> CGSize {
        guard seconds > 0 else { return .zero }
        let left = 1 - min(max(date.timeIntervalSince(startedAt) / seconds, 0), 1)
        return CGSize(width: start.width * left, height: start.height * left)
    }

    /// A frame each display refresh while the glide runs, then none, so a
    /// dot at rest costs nothing.
    struct Frames: TimelineSchedule {
        let glide: DotGlide

        func entries(from startDate: Date, mode: TimelineScheduleMode) -> [Date] {
            let end = glide.startedAt.addingTimeInterval(glide.seconds)
            guard glide.seconds > 0, end > startDate else { return [startDate] }
            // Above any display's rate; SwiftUI draws at the display's own.
            let step = mode == .lowFrequency ? 1.0 : 1.0 / 120
            return Array(stride(from: startDate, through: end, by: step)) + [end]
        }
    }
}

/// The camera's shape under a finger, kept for the next follow step. A
/// plain class on purpose: nothing re-renders when it changes.
final class MapLiveShape {
    private(set) var camera: MapCamera?
    private(set) var scale: GroundToScreen?

    func record(_ camera: MapCamera, scale: GroundToScreen?) {
        self.camera = camera
        if let scale { self.scale = scale }
    }

    func clear() {
        camera = nil
        scale = nil
    }
}

/// Pulsing blue "you are here" dot.
///
/// The pulse is read off the clock rather than started on appear: MapKit
/// rebuilds the annotation's view when its coordinate changes, which
/// restarted the pulse at every fix. Still under Reduce Motion.
struct UserDotView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// 0 to 1 and back over 2.8 s, eased like the old 1.4 s ease in and out.
    static func pulse(at date: Date) -> Double {
        (1 - cos(date.timeIntervalSinceReferenceDate / 1.4 * .pi)) / 2
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { context in
            let pulse = reduceMotion ? 0.5 : Self.pulse(at: context.date)
            ZStack {
                Circle()
                    .fill(Color.blue.opacity(0.25))
                    .frame(width: 44, height: 44)
                    .scaleEffect(0.8 + 0.45 * pulse)
                    .opacity(0.6 - 0.4 * pulse)
                Circle()
                    .fill(Color.blue)
                    .frame(width: 16, height: 16)
                    .overlay(Circle().stroke(.white, lineWidth: 3))
                    .shadow(radius: 3)
            }
        }
    }
}
