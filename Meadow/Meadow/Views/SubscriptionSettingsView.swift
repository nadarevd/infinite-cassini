import SwiftUI
import StoreKit

/// Manage Meadow+.
///
/// Apple owns cancellation and plan changes by policy, so this screen reports
/// status honestly and hands off to the system sheet rather than pretending to
/// do it itself. Pausing is not offered because StoreKit has no pause API —
/// see docs; that's an Apple platform limit, not an omission.
struct SubscriptionSettingsView: View {
    @Environment(AppModel.self) private var model

    @State private var showManage = false
    @State private var showPaywall = false
    @State private var isRestoring = false
    @State private var note: String?

    private var store: SubscriptionStore { model.subscriptions }

    var body: some View {
        List {
            statusSection

            if model.isPremium {
                Section {
                    Button {
                        showManage = true
                    } label: {
                        Label("Change or cancel plan", systemImage: "arrow.left.arrow.right")
                    }
                } footer: {
                    Text("Opens Apple's subscription settings. Switching between monthly and yearly, cancelling, and refunds are all handled there — Apple processes the payment, so only they can change it.")
                }

                Section {
                    Label {
                        Text("Pausing isn't available")
                    } icon: {
                        Image(systemName: "pause.circle")
                            .foregroundStyle(.secondary)
                    }
                } footer: {
                    Text("Apple's subscription system has no pause option on iOS. Cancelling keeps your access until the end of the period you've already paid for, and your garden and seeds stay exactly as they are if you come back.")
                }
            } else {
                Section {
                    Button {
                        showPaywall = true
                    } label: {
                        Label("See what's in Meadow+", systemImage: "sparkles")
                    }
                    Button {
                        Task { await restore() }
                    } label: {
                        Label(isRestoring ? "Restoring…" : "Restore purchases",
                              systemImage: "arrow.clockwise")
                    }
                    .disabled(isRestoring)
                } footer: {
                    Text("Meadow works without a subscription — planting, collecting, your garden and quests are free forever.")
                }
            }

            #if DEBUG
            Section("Developer") {
                Toggle("Simulate Meadow+", isOn: Binding(
                    get: { model.settings.devPremiumOverride },
                    set: { model.settings.devPremiumOverride = $0 }))
                Text("Debug builds only. Lets premium paths be tested before the app is enrolled for real purchases.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            #endif
        }
        .navigationTitle("Subscription")
        .navigationBarTitleDisplayMode(.inline)
        .task { await store.load() }
        .refreshable { await store.refreshEntitlement() }
        .manageSubscriptionsSheet(isPresented: $showManage)
        .sheet(isPresented: $showPaywall) { PaywallView(reason: .browsing) }
        .alert("Restore", isPresented: .init(
            get: { note != nil }, set: { if !$0 { note = nil } })) {
            Button("OK") { note = nil }
        } message: {
            Text(note ?? "")
        }
    }

    private var statusSection: some View {
        Section {
            LabeledContent("Status") {
                HStack(spacing: 6) {
                    if model.isPremium {
                        Image(systemName: "checkmark.seal.fill")
                            .foregroundStyle(Theme.meadowGreen)
                    }
                    Text(model.isPremium
                         ? (store.renewalState?.label ?? "Active")
                         : "Free")
                }
            }

            if let plan = store.activePlan {
                LabeledContent("Plan", value: plan.title)
            }

            if let expiry = store.expirationDate {
                LabeledContent(store.willAutoRenew ? "Renews" : "Access ends",
                               value: expiry.formatted(.dateTime.month(.abbreviated).day().year()))
            }

            if model.isPremium, !store.willAutoRenew {
                Text("Auto-renew is off. You keep Meadow+ until the date above.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("Meadow+")
        }
    }

    private func restore() async {
        isRestoring = true
        defer { isRestoring = false }
        do {
            try await store.restore()
            note = model.isPremium
                ? "Meadow+ restored."
                : "No active Meadow+ subscription was found on this Apple Account."
        } catch {
            note = error.localizedDescription
        }
    }
}
