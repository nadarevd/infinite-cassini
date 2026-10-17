import XCTest
import SwiftUI
import StoreKitTest
@testable import Meadow

/// Screenshots of every Meadow+ surface in light and dark, with live prices
/// from `Meadow.storekit` (a plain simulator launch has no StoreKit file).
/// Off unless `TEST_RUNNER_MEADOW_PLUS_SHOTS` names a folder to write into.
@MainActor
final class PlusScreenshotTests: XCTestCase {

    func testCaptureEverySurface() async throws {
        guard let folder = ProcessInfo.processInfo.environment["MEADOW_PLUS_SHOTS"] else {
            throw XCTSkip("Set TEST_RUNNER_MEADOW_PLUS_SHOTS to capture.")
        }
        let session = try SKTestSession(configurationFileNamed: "Meadow")
        session.resetToDefaultState()
        session.clearTransactions()

        // Run against the demo world (write its settings to the simulator
        // first) so the sheets show a real profile and real planted seeds.
        let model = AppModel()
        model.previewingPaywalls = true
        await model.reloadProfile()
        await model.loadGarden()
        if model.plantedSeeds.count < 3 {
            // The demo world plants nothing of yours until you walk: plant
            // three of your collected songs so the sheets have real seeds.
            for seed in model.collectedSeeds.prefix(3) {
                _ = try? await model.backend.plantSeed(track: seed.track, message: nil,
                                                      at: WriteLocation(latitude: 43.65, longitude: -79.38, places: []),
                                                      lifetime: 86_400)
            }
            await model.loadGarden()
        }
        await model.subscriptions.load()
        if model.subscriptions.products.isEmpty {
            // No StoreKit test session on this machine: stage the offers with
            // `Meadow.storekit`'s own prices, so the layout can still be seen.
            let yearly = PlusOfferCopy(price: "$35.99", period: .year, trialDays: 7)
            let monthly = PlusOfferCopy(price: "$4.99", period: .month, trialDays: nil)
            model.subscriptions.stagedOffers = [
                PlusPlanOffer(plan: .yearly, displayPrice: "$35.99", monthlyEquivalent: "$3.00/mo", copy: yearly,
                              savings: "Save 40%"),
                PlusPlanOffer(plan: .monthly, displayPrice: "$4.99", monthlyEquivalent: nil, copy: monthly),
            ]
        }
        let window = try XCTUnwrap(UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.keyWindow }.first)
        let original = window.rootViewController

        // Plan cards alone at iPhone SE / mini width, where they are tightest.
        let planCards = AnyView(PaywallView().frame(width: 320))
        let surfaces: [(String, PlusMembership?, AnyView)] = [
            ("paywall-full", .free, AnyView(PaywallView())),
            ("paywall-full-founding", .simulated("founding"), AnyView(PaywallView())),
            ("mini-skin", .free, AnyView(sheetBackdrop { MiniPaywallSheet(kind: .seasonSkin(.sparkle)) })),
            ("mini-background", .free, AnyView(sheetBackdrop { MiniPaywallSheet(kind: .backgroundAutoPlant) })),
            ("mini-stats", .free, AnyView(sheetBackdrop { MiniPaywallSheet(kind: .stats) })),
            ("mini-plant-limit", .free, AnyView(sheetBackdrop {
                PlantLimitSheet(limit: PlantLimit(usedToday: 3, dailyLimit: 3, usedThisWeek: 7, weeklyLimit: 10,
                                                  nextFreeAt: .now.addingTimeInterval(22_320)))
            })),
            ("paywall-320", .free, planCards),
            ("settings-trial", .simulated("trial"), AnyView(NavigationStack { PlusSettingsView() })),
            ("settings-founding", .simulated("founding"), AnyView(NavigationStack { PlusSettingsView() })),
            ("settings-free", .free, AnyView(NavigationStack { PlusSettingsView() })),
        ]
        let sizes: [(String, DynamicTypeSize)] = [("", .large), ("-ax", .accessibility3)]

        for (name, plus, view) in surfaces {
            for style in [UIUserInterfaceStyle.light, .dark] {
                for (suffix, size) in sizes where suffix.isEmpty || name == "paywall-full" || name == "paywall-320" {
                    model.simulatedPlus = plus
                    if let plus { model.applyPlus(plus) }
                    let host = UIHostingController(rootView: view
                        .environment(model)
                        .dynamicTypeSize(size))
                    window.rootViewController = host
                    window.overrideUserInterfaceStyle = style
                    try await Task.sleep(for: .seconds(2.5))
                    let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
                        window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
                    }
                    let path = "\(folder)/\(name)\(suffix)-\(style == .dark ? "dark" : "light").png"
                    try image.pngData()?.write(to: URL(fileURLWithPath: path))
                }
            }
        }
        window.rootViewController = original
        window.overrideUserInterfaceStyle = .unspecified
    }

    /// A sheet drawn at the bottom of a dimmed screen, as presented.
    private func sheetBackdrop<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        let sheet = content()
        return ZStack(alignment: .bottom) {
            Color.black.opacity(0.5).ignoresSafeArea()
            sheet
                .frame(height: 500)
                .background(Meadow.PlusSky.sheet)
                .clipShape(UnevenRoundedRectangle(topLeadingRadius: 38, topTrailingRadius: 38))
        }
    }
}
