import SwiftUI

/// Confirm planting a seed: track summary, optional message, weekly allowance.
struct DropSeedSheet: View {
    var track: MusicTrack
    var onPlanted: () -> Void

    @Environment(AppModel.self) private var model
    @State private var message = ""
    @State private var isPlanting = false

    private let messageLimit = 140

    private var outOfDrops: Bool { (model.remainingDropsThisWeek ?? 1) <= 0 }

    /// What to say when the week's drops are gone.
    ///
    /// With nothing to sell, the honest line is when they come back. Worded
    /// once here because it appears on the footer label, in the toast from the
    /// plant button, and again from the tab bar.
    private var outOfDropsMessage: String {
        BetaMode.sellsSubscription
            ? "Weekly drop limit reached — upgrade for unlimited"
            : "That's all \(GameRules.freeWeeklyDropLimit) of your seeds for this week. They come back Monday."
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                ArtworkView(url: track.artworkURL, size: 140, cornerRadius: 20)
                    .shadow(color: .black.opacity(0.25), radius: 12, y: 6)
                    .padding(.top, 12)

                VStack(spacing: 4) {
                    Text(track.title)
                        .font(.title3.bold())
                        .multilineTextAlignment(.center)
                    Text(track.artistName)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    if let genre = track.genre {
                        Text(genre)
                            .font(.caption.weight(.medium))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Color.accentColor.opacity(0.15), in: Capsule())
                            .foregroundStyle(Color.accentColor)
                    }
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Leave a note (optional)")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(.secondary)
                    TextField("Why this song, why here?", text: $message, axis: .vertical)
                        .lineLimit(3...5)
                        .padding(12)
                        .background(Color(.secondarySystemBackground),
                                    in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .onChange(of: message) { _, newValue in
                            if newValue.count > messageLimit {
                                message = String(newValue.prefix(messageLimit))
                            }
                        }
                    Text("\(message.count)/\(messageLimit)")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
                .padding(.horizontal, 20)

                if let remaining = model.remainingDropsThisWeek {
                    Label(remaining > 0
                          ? "\(remaining) of \(GameRules.freeWeeklyDropLimit) weekly drops remaining"
                          : outOfDropsMessage,
                          systemImage: remaining > 0 ? "leaf.circle" : "clock.badge.checkmark")
                        .font(.footnote)
                        .foregroundStyle(remaining > 0 ? .secondary : Color.orange)
                } else {
                    Label("Unlimited drops", systemImage: "infinity")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Button {
                    // Out of free drops. With nothing to sell, the button
                    // says so and stops, rather than opening a paywall that
                    // does not exist in this build.
                    guard !outOfDrops else {
                        if BetaMode.sellsSubscription {
                            model.presentPaywall(.dropLimit)
                        } else {
                            model.toasts.show(outOfDropsMessage, symbol: "clock.badge.checkmark")
                        }
                        return
                    }
                    Task {
                        isPlanting = true
                        let planted = await model.plantSeed(
                            track: track,
                            message: message.trimmingCharacters(in: .whitespacesAndNewlines))
                        isPlanting = false
                        if planted { onPlanted() }
                    }
                } label: {
                    Label(isPlanting ? "Planting…"
                          : outOfDrops ? "Weekly limit reached"
                          : "Plant Seed Here",
                          systemImage: outOfDrops ? "sparkles" : "leaf.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
                .disabled(isPlanting)
                .padding(.horizontal, 20)

                Text("Planted at your current location · visible to anyone within \(Int(GameRules.discoveryRadius))m · lives for \(Int(GameRules.freeSeedLifetime / 86400)) days")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }
            .padding(.bottom, 24)
        }
        .navigationTitle("Confirm")
        .navigationBarTitleDisplayMode(.inline)
        #if DEBUG
        .task {
            guard (Autopilot.scene == .plant || Autopilot.scene == .reel), !model.settings.usesMeadowServer else { return }
            Autopilot.mark("confirm")
            if Autopilot.scene == .reel {
                try? await Task.sleep(for: .seconds(0.3))
                for character in "For your next adventure ✨" {
                    guard !Task.isCancelled else { return }
                    message.append(character)
                    try? await Task.sleep(for: .milliseconds(30))
                }
                try? await Task.sleep(for: .seconds(0.75))
            } else {
                message = "A little sunshine for your walk."
                try? await Task.sleep(for: .seconds(3))
            }
            guard !Task.isCancelled, !outOfDrops, !isPlanting else { return }
            isPlanting = true
            let planted = await model.plantSeed(track: track, message: message)
            isPlanting = false
            if planted {
                Autopilot.didPlant = true
                Autopilot.mark("planted")
                onPlanted()
            }
        }
        #endif
    }
}
