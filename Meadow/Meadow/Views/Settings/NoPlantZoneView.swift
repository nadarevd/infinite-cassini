import SwiftUI
import MapKit

/// Settings → Auto-plant → No-plant zone. Home and its radius stay in this
/// phone's settings and are never sent anywhere: the only thing the server
/// ever learns is that no seed was planted, which says nothing.
struct NoPlantZoneView: View {
    @Environment(AppModel.self) private var model
    @State private var confirmRemove = false
    @State private var isEditing = false
    @State private var camera: MapCameraPosition = .userLocation(fallback: .automatic)

    private var home: AutoPlantRule.HomeZone? { model.settings.autoPlantHome }

    var body: some View {
        Form {
            Section {
                map
                    .frame(height: 300)
                    .listRowInsets(EdgeInsets())
            }

            if let home {
                Section {
                    LabeledContent("Radius", value: DistanceText.format(home.radius))
                    editButton("Edit Home")
                } header: {
                    Text("Home")
                } footer: {
                    Text("Auto-plant never plants inside this circle. Home stays on this iPhone.")
                }

                Section {
                    Button("Remove Home", role: .destructive) { confirmRemove = true }
                        .foregroundStyle(Meadow.statusError)
                        .confirmationDialog("Remove Home?", isPresented: $confirmRemove, titleVisibility: .visible) {
                            Button("Remove Home", role: .destructive) { model.settings.autoPlantHome = nil }
                        } message: {
                            Text("Auto-plant pauses until you set Home again.")
                        }
                }
            } else {
                Section {
                    editButton("Set Home")
                } footer: {
                    Text("Seeds are public. Set Home before Auto-plant runs, so it never plants where you live.")
                }
            }
        }
        .navigationTitle("No-plant zone")
        .navigationBarTitleDisplayMode(.inline)
        .toastSlotUnderBar()
        .navigationDestination(isPresented: $isEditing) { HomeZoneEditor(home: home) }
        #if DEBUG
        // A push from a push on launch is dropped, so the screenshot route waits a beat.
        .task {
            guard AppModel.debugScreen == "zone-edit" else { return }
            try? await Task.sleep(for: .seconds(1))
            isEditing = true
        }
        #endif
        .onChange(of: home, initial: true) { _, home in recentre(on: home) }
    }

    private var map: some View {
        Map(position: $camera, interactionModes: []) {
            if let home {
                let centre = CLLocationCoordinate2D(latitude: home.latitude, longitude: home.longitude)
                MapCircle(center: centre, radius: home.radius)
                    .foregroundStyle(Color.accentColor.opacity(0.18))
                    .stroke(Color.accentColor, lineWidth: 2)
                Annotation("Home", coordinate: centre) {
                    Image(systemName: "house.fill")
                        .font(.body)
                        .foregroundStyle(.white)
                        .frame(width: 40, height: 40)
                        .background(Color.accentColor, in: .circle)
                        .shadow(color: .black.opacity(0.25), radius: 4, y: 3)
                }
                .annotationTitles(.hidden)
            } else {
                UserAnnotation()
            }
        }
        .mapStyle(.standard(pointsOfInterest: .excludingAll))
        .accessibilityLabel(home.map { "Map of the no-plant zone, \(DistanceText.format($0.radius)) around Home" }
                            ?? "Map of where you are")
    }

    /// Opens the editor, which starts from the saved centre and radius.
    private func editButton(_ title: String) -> some View {
        Button(title) { isEditing = true }
            .foregroundStyle(Meadow.link)
    }

    /// The whole circle in view, with a margin.
    private func recentre(on home: AutoPlantRule.HomeZone?) {
        guard let home else { return }
        let centre = CLLocationCoordinate2D(latitude: home.latitude, longitude: home.longitude)
        withAnimation {
            camera = .region(MKCoordinateRegion(center: centre, latitudinalMeters: home.radius * 2.6,
                                                longitudinalMeters: home.radius * 2.6))
        }
    }
}
