import SwiftUI

/// The custom look's colours as a list, for accessibility text sizes.
///
/// The tools menu sizes its palette chips with the text, and at these sizes
/// only three of the five fit; a submenu is no better, since the menu's own
/// height cuts it off after three rows. A sheet has the room for all five.
struct MapColourSheet: View {
    @Binding var selection: MapTint
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Picker("Map colour", selection: $selection) {
                    ForEach(MapTint.allCases) { tint in
                        Label {
                            Text(tint.name(in: colorScheme))
                        } icon: {
                            Image(systemName: "circle.fill")
                                .foregroundStyle(tint.chip(in: colorScheme))
                        }
                        .tag(tint)
                    }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            }
            .navigationTitle("Map colour")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
