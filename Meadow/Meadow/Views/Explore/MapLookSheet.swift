import SwiftUI

/// Picking how the map looks.
struct MapLookSheet: View {
    @Binding var selection: MapLook
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(MapLook.allCases) { look in
                        Button { choose(look) } label: { row(look) }
                            .buttonStyle(.plain)
                    }
                } footer: {
                    Text("Meadow keeps points of interest off in every look, so the map shows seeds and streets and nothing that wants your attention.")
                }
            }
            .navigationTitle("Map style")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }

    private func row(_ look: MapLook) -> some View {
        HStack(spacing: 14) {
            Image(systemName: look.symbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(selection == look ? Meadow.onAccent : Color.accentColor)
                .frame(width: 38, height: 38)
                .background {
                    if selection == look {
                        Circle().fill(Color.accentColor)
                    } else {
                        Circle().fill(Color.accentColor.opacity(0.14))
                    }
                }

            VStack(alignment: .leading, spacing: 2) {
                Text(look.title).font(.body.weight(.medium))
                Text(look.detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)

            if selection == look {
                Image(systemName: "checkmark")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.accentColor)
            }
        }
        .padding(.vertical, 4)
        .contentShape(.rect)
        .accessibilityAddTraits(selection == look ? [.isSelected, .isButton] : .isButton)
    }

    private func choose(_ look: MapLook) {
        guard look != selection else { return }
        withAnimation(.snappy(duration: 0.2)) { selection = look }
    }
}
