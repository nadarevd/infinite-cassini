import SwiftUI
import MapKit

/// The exploration map — Meadow's home screen. Seeds appear within the
/// discovery radius; walk up to one (25m) to collect it.
struct ExploreMapView: View {
    @Environment(AppModel.self) private var model

    @State private var camera: MapCameraPosition = .automatic
    @State private var cameraDistance: Double = 900
    /// Tilt/heading/centre are mirrored out of the live camera so that
    /// follow-the-user and recenter can rebuild a camera without flattening
    /// whatever 3D view the user set up.
    @State private var cameraPitch: Double = 0
    @State private var cameraHeading: Double = 0
    @State private var cameraCenter: CLLocationCoordinate2D?
    @State private var isFollowing = true
    @State private var selectedCluster: SeedCluster?
    /// Set while a stack sheet is closing, then opened once it's gone —
    /// presenting a second sheet during dismissal drops it.
    @State private var pendingSeed: Seed?
    @State private var showQuests = false
    @State private var showAppleMusic = false
    @State private var showMapLook = false
    /// Ground metres per screen point, for sizing the cluster radius.
    @State private var metersPerPoint: Double = 1
    @State private var mapHeight: Double = 1

    /// Marker size in points; seeds closer together than this on screen merge.
    private static let clusterRadiusPoints: Double = 46

    private var clusters: [SeedCluster] {
        SeedClustering.cluster(model.visibleSeeds,
                               thresholdMeters: Self.clusterRadiusPoints * metersPerPoint)
    }

    var body: some View {
        Map(position: $camera, interactionModes: [.pan, .zoom, .rotate, .pitch]) {
            if let user = model.location.currentCoordinate {
                MapCircle(center: user, radius: GameRules.discoveryRadius)
                    .foregroundStyle(Color.accentColor.opacity(0.06))
                    .stroke(Color.accentColor.opacity(0.35), lineWidth: 1.5)

                Annotation("", coordinate: user, anchor: .center) {
                    UserDotView()
                }
                .annotationTitles(.hidden)
            }

            ForEach(clusters) { cluster in
                Annotation("", coordinate: cluster.coordinate, anchor: .bottom) {
                    Group {
                        if cluster.isSingle {
                            SeedMarkerView(seed: cluster.representative)
                        } else {
                            ClusterMarkerView(cluster: cluster)
                        }
                    }
                    .onTapGesture {
                        if cluster.isSingle {
                            model.open(cluster.representative)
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
        // leave it alone. `onTapGesture` is a discrete recogniser, so MapKit's
        // own continuous gestures win a drag outright and this never fires —
        // which is exactly the distinction wanted, for free.
        //
        // Seed markers are buttons, so a tap on one is consumed before it
        // reaches here and still opens that seed.
        .onTapGesture {
            guard model.seedPlayer.detent > .pill else { return }
            withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                model.seedPlayer.closeSeed(isPlaying: model.player.isPlaying)
            }
        }
        .onGeometryChange(for: Double.self) { $0.size.height } action: { mapHeight = $0 }
        .onMapCameraChange(frequency: .onEnd) { context in
            cameraDistance = context.camera.distance
            cameraPitch = context.camera.pitch
            cameraHeading = context.camera.heading
            cameraCenter = context.camera.centerCoordinate
            // One degree of latitude is ~111 km anywhere on Earth, which is
            // accurate enough to decide whether two markers would collide.
            let metresTall = context.region.span.latitudeDelta * 111_000
            metersPerPoint = mapHeight > 0 ? metresTall / mapHeight : 1
            if isFollowing, let user = model.location.currentCoordinate {
                let center = context.camera.centerCoordinate
                let drift = CLLocation(latitude: center.latitude, longitude: center.longitude)
                    .distance(from: CLLocation(latitude: user.latitude, longitude: user.longitude))
                if drift > 40 { isFollowing = false }
            }
        }
        .onChange(of: model.location.currentCoordinate) { _, newValue in
            guard let coordinate = newValue else { return }
            if isFollowing {
                withAnimation(.easeInOut(duration: 0.4)) {
                    camera = .camera(MapCamera(centerCoordinate: coordinate,
                                               distance: cameraDistance,
                                               heading: cameraHeading,
                                               pitch: cameraPitch))
                }
            }
        }
        .overlay(alignment: .top) { topBar }
        .overlay(alignment: .bottomTrailing) { locateButton }
        .overlay(alignment: .bottomLeading) { dropsRemainingPill }
        // No seed sheet here any more — a tap hands the seed to the player,
        // which opens over the map instead of covering it.
        .sheet(item: $selectedCluster, onDismiss: {
            if let pendingSeed {
                model.open(pendingSeed)
                self.pendingSeed = nil
            }
        }) { cluster in
            SeedStackSheet(seeds: cluster.seeds) { seed in
                pendingSeed = seed
                selectedCluster = nil
            }
            .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showAppleMusic) {
            AppleMusicImportSheet()
        }
        .sheet(isPresented: $showMapLook) {
            @Bindable var model = model
            MapLookSheet(selection: $model.settings.mapLook)
        }
        .sheet(isPresented: $showQuests) {
            QuestsView()
                .presentationDetents([.medium, .large])
                .presentationBackgroundInteraction(.enabled(upThrough: .medium))
                .presentationDragIndicator(.visible)
        }
    }

    // MARK: - Top bar

    private var topBar: some View {
        GlassEffectContainer(spacing: 8) {
            HStack(spacing: 8) {
                // Avatar only: five controls now share this row, and the
                // wordmark was squeezing itself onto three lines.
                AvatarView(profile: model.me, size: 32)
                    .padding(4)
                    .glassEffect(.regular, in: .circle)

                Spacer(minLength: 0)

                if !model.nearbyGenres.isEmpty { genreFilter }

                mapButton("map", label: "Map style") { showMapLook = true }

                if is3D {
                    mapButton("view.2d", label: "Flatten map") { setPitch(0) }
                } else {
                    mapButton("view.3d", label: "Tilt to 3D") { setPitch(Self.tiltedPitch) }
                }

                #if DEBUG
                mapButton(model.location.isSimulating ? "figure.walk.motion" : "testtube.2",
                          label: model.location.isSimulating ? "Stop simulated walk" : "Simulate walk",
                          isActive: model.location.isSimulating) {
                    if model.location.isSimulating {
                        model.location.stopSimulation()
                    } else {
                        model.location.startSimulation()
                        isFollowing = true
                    }
                }
                #endif

                mapButton("music.note.list", label: "Import to Apple Music") {
                    showAppleMusic = true
                }

                questsButton
            }
        }
        .padding(.horizontal, 16)
    }

    private var genreFilter: some View {
        Menu {
            Button("All genres") { model.activeGenreFilter = nil }
            Divider()
            ForEach(model.nearbyGenres, id: \.self) { genre in
                Button {
                    model.activeGenreFilter = genre
                } label: {
                    if model.activeGenreFilter == genre {
                        Label(genre, systemImage: "checkmark")
                    } else {
                        Text(genre)
                    }
                }
            }
        } label: {
            Image(systemName: model.activeGenreFilter == nil
                  ? "line.3.horizontal.decrease.circle"
                  : "line.3.horizontal.decrease.circle.fill")
                .font(.title3)
                .frame(width: 40, height: 40)
        }
        .glassEffect(model.activeGenreFilter == nil ? .regular : .regular.tint(Color.accentColor.opacity(0.5)), in: .circle)
        .accessibilityLabel("Filter by genre")
    }

    /// Quests live here rather than in the tab bar — they're a thing you do
    /// while you're out walking, not a destination.
    private var questsButton: some View {
        let completed = model.quests.filter(\.isComplete).count

        return Button {
            showQuests = true
        } label: {
            Image(systemName: "trophy.fill")
                .font(.title3)
                .frame(width: 40, height: 40)
                .overlay(alignment: .topTrailing) {
                    if completed > 0 {
                        Text("\(completed)")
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
        .accessibilityLabel(completed > 0 ? "Quests, \(completed) complete" : "Quests")
        .animation(.bouncy, value: completed)
    }

    // MARK: - Locate button

    /// The leaf button used to expand a cluster of map controls; those now live
    /// in the top bar, so the primary action here is simply "take me back".
    private var locateButton: some View {
        Button {
            model.location.stopSimulation()
            isFollowing = true
            if let user = model.location.currentCoordinate {
                withAnimation(.easeInOut) {
                    camera = .camera(MapCamera(centerCoordinate: user,
                                               distance: 900,
                                               heading: cameraHeading,
                                               pitch: cameraPitch))
                }
            }
        } label: {
            Image(systemName: isFollowing ? "location.fill" : "location")
                .font(.title2.bold())
                .frame(width: 56, height: 56)
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(.glassProminent)
        .buttonBorderShape(.circle)
        .clipShape(Circle())
        .accessibilityLabel("Recenter on me")
        .padding(.trailing, 16)
        .padding(.bottom, 24 + model.seedPlayer.clearance)
        .animation(.spring(response: 0.36, dampingFraction: 0.86),
                   value: model.seedPlayer.clearance)
    }

    /// Small glass circle used by every top-bar map control.
    private func mapButton(_ symbol: String, label: String, isActive: Bool = false,
                           action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.title3)
                .frame(width: 40, height: 40)
        }
        .glassEffect(isActive ? .regular.tint(Color.accentColor.opacity(0.5)) : .regular, in: .circle)
        .accessibilityLabel(label)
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

    @ViewBuilder
    private var dropsRemainingPill: some View {
        if let remaining = model.remainingDropsThisWeek {
            HStack(spacing: 6) {
                Image(systemName: "leaf.circle")
                    .foregroundStyle(Color.accentColor)
                Text("\(remaining) drops left")
                    .font(.caption.weight(.semibold))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .glassEffect()
            .padding(.leading, 16)
            .padding(.bottom, 32 + model.seedPlayer.clearance)
            .animation(.spring(response: 0.36, dampingFraction: 0.86),
                       value: model.seedPlayer.clearance)
        }
    }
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
