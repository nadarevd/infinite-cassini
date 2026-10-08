import XCTest
@testable import Meadow

final class AppleMusicPromptTests: XCTestCase {
    private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)

    func testShownUntilAnswered() {
        var prompt = AppleMusicPrompt()
        check(prompt.isShown(featureOn: false, now: start), "fresh install sees it")
        check(!prompt.isShown(featureOn: true, now: start), "never while the feature is on")
        prompt.accept()
        check(!prompt.isShown(featureOn: false, now: start), "yes ends it")
    }

    func testOneDismissalEarnsOneMoreLook() {
        var prompt = AppleMusicPrompt()
        prompt.dismiss(now: start)
        check(!prompt.isShown(featureOn: false, now: start.addingTimeInterval(60)), "gone right after")
        let later = start.addingTimeInterval(AppleMusicPrompt.reappearAfter)
        check(prompt.isShown(featureOn: false, now: later), "back once, days later")
        prompt.dismiss(now: later)
        check(!prompt.isShown(featureOn: false, now: later.addingTimeInterval(1e8)), "then gone for good")
    }

    func testLegacyFlagShowsOnceMore() {
        let defaults = UserDefaults(suiteName: "AppleMusicPromptTests")!
        defaults.removePersistentDomain(forName: "AppleMusicPromptTests")
        defaults.set(true, forKey: "meadow.appleMusicExplainerDismissed")
        var prompt = AppleMusicPrompt.load(from: defaults)
        check(prompt.isShown(featureOn: false, now: start), "old dismissal gets its second look")
        prompt.dismiss(now: start)
        prompt.save(to: defaults)
        check(!AppleMusicPrompt.load(from: defaults).isShown(featureOn: false, now: start.addingTimeInterval(1e8)),
              "and then stays away")
    }
}
