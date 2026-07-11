import SwiftUI

/// Meadow+ paywall. Purchases are mocked until StoreKit lands — "subscribing"
/// flips the local entitlement so every premium path can be tested end-to-end.
/// Feature set is a first pass; validate with market analysis before pricing.
struct PaywallView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    private let perks: [(symbol: String, title: String, detail: String)] = [
        ("infinity", "Unlimited seed drops",
         "No weekly cap — plant a trail across the whole city."),
        ("hourglass.bottomhalf.filled", "30-day seeds",
         "Your seeds live four times longer before wilting."),
        ("paintbrush.fill", "Exclusive cosmetics",
         "Gold, Neon and Vinyl marker skins plus premium banners."),
        ("sparkle.magnifyingglass", "Advanced stats",
         "Heatmaps of where your seeds get picked up (coming soon)."),
        ("bell.badge.fill", "Priority notifications",
         "Instant pings when your seeds hit milestones."),
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 44))
                        .foregroundStyle(Color(red: 0.95, green: 0.78, blue: 0.30))
                        .padding(.top, 20)

                    Text("Meadow+")
                        .font(.largeTitle.bold())
                    Text("For the planters who keep the city singing.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    VStack(spacing: 14) {
                        ForEach(perks, id: \.title) { perk in
                            HStack(alignment: .top, spacing: 14) {
                                Image(systemName: perk.symbol)
                                    .font(.title3)
                                    .foregroundStyle(Color.accentColor)
                                    .frame(width: 30)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(perk.title)
                                        .font(.subheadline.weight(.semibold))
                                    Text(perk.detail)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer(minLength: 0)
                            }
                        }
                    }
                    .padding(18)
                    .background(Color(.secondarySystemBackground),
                                in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .padding(.horizontal, 16)

                    if model.settings.isPremium {
                        Label("You're a Meadow+ member", systemImage: "checkmark.seal.fill")
                            .font(.headline)
                            .foregroundStyle(Color.accentColor)

                        Button("Cancel membership (dev)") {
                            model.settings.isPremium = false
                        }
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    } else {
                        Button {
                            model.settings.isPremium = true
                            model.toasts.show("Welcome to Meadow+ ✨", symbol: "sparkles")
                            dismiss()
                        } label: {
                            VStack(spacing: 2) {
                                Text("Join Meadow+")
                                    .font(.headline)
                                Text("$4.99/month · placeholder pricing")
                                    .font(.caption2)
                                    .opacity(0.8)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                        }
                        .buttonStyle(.glassProminent)
                        .controlSize(.large)
                        .padding(.horizontal, 16)

                        Text("Purchases are simulated in this build — StoreKit integration comes with the App Store release.")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 32)
                    }
                }
                .padding(.bottom, 30)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                }
            }
        }
    }
}
