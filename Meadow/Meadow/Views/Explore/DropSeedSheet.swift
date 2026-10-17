import SwiftUI

/// Confirm planting a seed: track summary, optional message, weekly allowance.
struct DropSeedSheet: View {
    var track: MusicTrack
    var onPlanted: () -> Void

    @Environment(AppModel.self) private var model
    @State private var message = ""
    @State private var isPlanting = false
    /// Why the last plant failed, shown on this sheet rather than as a toast
    /// hidden behind it.
    @State private var failure: String?

    private let messageLimit = 140

    private var outOfDrops: Bool { (model.remainingDropsThisWeek ?? 1) <= 0 }

    var body: some View {
        ScrollView {
            // Out of seeds takes the whole step: a note and a plant button
            // that cannot do anything until Monday are only in the way.
            if outOfDrops {
                OutOfSeedsView(track: track, weeklyLimit: model.allowance.weeklyLimit ?? 0, action: upsell)
            } else {
                plantingForm
            }
        }
        .navigationTitle("Confirm")
        .alert("Couldn't plant", isPresented: Binding(get: { failure != nil },
                                                     set: { if !$0 { failure = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(failure ?? "")
        }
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
            let outcome = await model.plantSeed(track: track, message: message)
            isPlanting = false
            if outcome == .planted {
                Autopilot.didPlant = true
                Autopilot.mark("planted")
                onPlanted()
            }
        }
        #endif
    }

    /// The upgrade, offered in place of the plant button once there is a tier
    /// to sell. Nil in the beta, where the honest answer is simply Monday.
    private var upsell: OutOfSeedsView.Action? {
        guard BetaMode.sellsSubscription else { return nil }
        return .init(title: "Get unlimited seeds") {
            // Present after this sheet is gone: never one sheet from another.
            onPlanted()
            Task {
                try? await Task.sleep(for: .seconds(0.4))
                model.presentPaywall(.dropLimit)
            }
        }
    }

    private var plantingForm: some View {
        VStack(spacing: 20) {
            PlayableArtwork(track: track)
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
                // Only ever positive here: none left shows `OutOfSeedsView`.
                // No "weekly": a daily limit is planned beside the weekly one.
                Label(remaining == 1 ? "1 seed left to plant" : "\(remaining) seeds left to plant",
                      systemImage: "leaf.circle")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                Label("Unlimited seeds", systemImage: "infinity")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Button {
                Task {
                    isPlanting = true
                    let outcome = await model.plantSeed(
                        track: track,
                        message: message.trimmingCharacters(in: .whitespacesAndNewlines))
                    isPlanting = false
                    switch outcome {
                    case .planted: onPlanted()
                    case .failed(let reason): failure = reason
                    }
                }
            } label: {
                Label(isPlanting ? "Planting…" : "Plant Seed Here", systemImage: "leaf.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.glassProminent)
            .controlSize(.large)
            .disabled(isPlanting)
            .padding(.horizontal, 20)

        }
        .padding(.bottom, 24)
    }
}
