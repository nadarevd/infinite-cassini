import Foundation

/// The analytics both onboarding flows send as they move, decided in one
/// place so the old flow and v3 report the funnel the same way.
///
/// Steps are named by the flow's own enum (`OnboardingStep`'s raw values,
/// `OnboardingV3Step`'s case names), with `flow` saying which: enum cases,
/// never anything typed, as `Analytics` requires.
struct OnboardingFunnel {
    enum Flow: String { case classic = "v1", guided = "v3" }

    struct Entry: Equatable {
        var event: Analytics.Event
        var props: [String: Analytics.Value]
    }

    let flow: Flow

    /// What moving from `old` to `new` sends. Forward finishes the step left
    /// behind; either way the step arrived at was shown. Entering the old
    /// flow's tour starts it (v3's tour is its first beats; see `OnboardingV3Flow.logMove`).
    func moved(from old: String?, to new: String, forward: Bool) -> [Entry] {
        var entries: [Entry] = []
        if forward, let old { entries.append(entry(.onboardingStepDone, step: old)) }
        entries.append(entry(.onboardingStepShown, step: new))
        if forward, new == "tour" {
            entries.append(Entry(event: .onboardingTourStarted, props: ["flow": .string(flow.rawValue)]))
        }
        return entries
    }

    func entry(_ event: Analytics.Event, step: String) -> Entry {
        Entry(event: event, props: ["step": .string(step), "flow": .string(flow.rawValue)])
    }
}

extension Analytics {
    func log(_ entries: [OnboardingFunnel.Entry]) {
        for entry in entries { log(entry.event, entry.props) }
    }
}
