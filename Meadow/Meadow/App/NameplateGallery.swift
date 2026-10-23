#if DEBUG
import SwiftUI

/// The `nameplates` autopilot scene: every nameplate, full above compact,
/// animating, grouped as the prototype groups them. A segmented control
/// freezes them at the start, a third or two thirds of the loop, for
/// comparing with the web prototype. `MEADOW_NAMEPLATES_COUNT` shows only the
/// first n full plates (frame-rate checks: 6 on an iPhone SE).
struct NameplateGallery: View {
    @State private var frozen: Int = -1
    private let count = ProcessInfo.processInfo.environment["MEADOW_NAMEPLATES_COUNT"].flatMap(Int.init)
    private let catalog = NameplateStore.bundled

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Picker("Time", selection: $frozen) {
                    Text("Live").tag(-1)
                    Text("0").tag(0)
                    Text("1/3").tag(1)
                    Text("2/3").tag(2)
                }
                .pickerStyle(.segmented)
                if let count {
                    ForEach(catalog.prefix(count)) { entry in
                        plate(entry, .full)
                    }
                } else {
                    ForEach(NameplateGroup.allCases, id: \.self) { group in
                        Text(group.rawValue.capitalized).font(.headline).foregroundStyle(.white)
                        ForEach(catalog.filter { $0.group == group }) { entry in
                            VStack(alignment: .leading, spacing: 8) {
                                Text(entry.name).font(.caption).foregroundStyle(.secondary)
                                plate(entry, .full)
                                plate(entry, .compact).frame(maxWidth: 300)
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(Color(red: 0x0b / 255, green: 0x0b / 255, blue: 0x10 / 255).ignoresSafeArea())
        .preferredColorScheme(.dark)
    }

    private func plate(_ entry: NameplateDefinition, _ size: NameplateSize) -> some View {
        let loop = NameplateLibrary.bundled.scene(for: entry.id)?.loop ?? 6
        return NameplateView(nameplateID: entry.id, name: "Ava Morales",
                             subtitle: "Seed planter · 128 seeds", avatar: Circle().fill(.orange),
                             size: size, time: frozen < 0 ? nil : loop * Double(frozen) / 3)
    }
}
#endif
