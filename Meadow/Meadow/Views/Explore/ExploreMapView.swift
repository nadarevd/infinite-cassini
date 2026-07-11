import SwiftUI
import MapKit

/// The exploration map — Meadow's home screen. Seeds appear within the
/// discovery radius; walk up to one (25m) to collect it.
struct ExploreMapView: View {
    @Environment(AppModel.self) private var model

    @State private var camera: MapCameraPosition = .automatic
    @State private var cameraDistance: Double = 900
    @State private var isFollowing = true
    @State private var controlsExpanded = false
    @State private var selectedSeed: Seed?
    @State private var showSearch = false
    @Namespace private var glassNamespace

    var body: some View {
        Map(position: $camera, interactionModes: [.pan, .zoom, .rotate]) {
            if let user = model.location.currentCoordinate {
                MapCircle(center: user, radius: GameRules.discoveryRadius)
                    .foregroundStyle(Color.accentColor.opacity(0.06))
                    .stroke(Color.accentColor.opacity(0.35), lineWidth: 1.5)

                Annotation("", coordinate: user, anchor: .center) {
                    UserDotView()
                }
                .annotationTitles(.hidden)
            }

            ForEach(model.visibleSeeds) { seed in
                Annotation("", coordinate: seed.coordinate, anchor: .bottom) {
                    SeedMarkerView(seed: seed)
                        .onTapGesture { selectedSeed = seed }
                }
                .annotationTitles(.hidden)
            }
        }
        .mapStyle(.standard(elevation: .realistic, pointsOfInterest: .excludingAll, showsTraffic: false))
        .mapControlVisibility(.hidden)
        .ignoresSafeArea(edges: .bottom)
        .onMapCameraChange(frequency: .onEnd) { context in
            cameraDistance = context.camera.distance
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
                    camera = .camera(MapCamera(centerCoordinate: coordinate, distance: cameraDistance))
                }
            }
            Task { await model.handleLocationChange(coordinate) }
        }
        .overlay(alignment: .top) { topBar }
        .overlay(alignment: .bottomTrailing) { controlCluster }
        .overlay(alignment: .bottomLeading) { dropsRemainingPill }
        .sheet(item: $selectedSeed) { seed in
            SeedDetailSheet(seed: seed)
                .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showSearch) {
            MusicSearchSheet()
        }
    }

    // MARK: - Top bar

    private var topBar: some View {
        GlassEffectContainer(spacing: 12) {
            HStack(spacing: 12) {
                HStack(spacing: 8) {
                    AvatarView(profile: model.me, size: 28)
                    Text("Meadow")
                        .font(.headline)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .glassEffect()

                Spacer()

                if !model.nearbyGenres.isEmpty {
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
                }
            }
        }
        .padding(.horizontal, 16)
    }

    // MARK: - Floating control cluster (morphing Liquid Glass)

    private var controlCluster: some View {
        GlassEffectContainer(spacing: 18) {
            VStack(spacing: 14) {
                if controlsExpanded {
                    clusterButton("magnifyingglass", label: "Plant a seed") {
                        showSearch = true
                        withAnimation(.bouncy) { controlsExpanded = false }
                    }
                    .glassEffectID("plant", in: glassNamespace)

                    clusterButton("location.fill", label: "Recenter") {
                        model.location.stopSimulation()
                        isFollowing = true
                        if let user = model.location.currentCoordinate {
                            withAnimation(.easeInOut) {
                                camera = .camera(MapCamera(centerCoordinate: user, distance: 900))
                            }
                        }
                        withAnimation(.bouncy) { controlsExpanded = false }
                    }
                    .glassEffectID("locate", in: glassNamespace)

                    #if DEBUG
                    clusterButton(model.location.isSimulating ? "figure.walk.motion" : "testtube.2",
                                  label: model.location.isSimulating ? "Stop walking" : "Simulate walk") {
                        if model.location.isSimulating {
                            model.location.stopSimulation()
                        } else {
                            model.location.startSimulation()
                            isFollowing = true
                        }
                        withAnimation(.bouncy) { controlsExpanded = false }
                    }
                    .glassEffectID("simulate", in: glassNamespace)
                    #endif
                }

                Button {
                    withAnimation(.bouncy(duration: 0.35)) { controlsExpanded.toggle() }
                } label: {
                    Image(systemName: controlsExpanded ? "xmark" : "leaf.fill")
                        .font(.title2.bold())
                        .frame(width: 56, height: 56)
                }
                .buttonStyle(.glassProminent)
                .buttonBorderShape(.circle)
                .clipShape(Circle())
                .glassEffectID("toggle", in: glassNamespace)
            }
        }
        .padding(.trailing, 16)
        .padding(.bottom, 24)
    }

    private func clusterButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.title3)
                .frame(width: 48, height: 48)
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .accessibilityLabel(label)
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
            .padding(.bottom, 32)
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
