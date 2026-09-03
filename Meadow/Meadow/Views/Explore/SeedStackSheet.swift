import SwiftUI

/// Disambiguation list for a cluster: pick which of the stacked seeds you meant.
struct SeedStackSheet: View {
    var seeds: [Seed]
    var onSelect: (Seed) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(seeds) { seed in
                Button {
                    onSelect(seed)
                } label: {
                    HStack(spacing: 12) {
                        SeedRowView(seed: seed)
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                }
                .buttonStyle(.plain)
            }
            .listStyle(.plain)
            .navigationTitle("\(seeds.count) seeds here")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                }
            }
        }
    }
}
