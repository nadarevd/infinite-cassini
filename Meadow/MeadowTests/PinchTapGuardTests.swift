import XCTest
@testable import Meadow

final class PinchTapGuardTests: XCTestCase {
    func testTapAllowedWithoutPinch() {
        check(PinchTapGuard().allowsTap(at: Date(timeIntervalSince1970: 100)), "a clean tap opens")
    }

    func testNoTapDuringOrJustAfterPinch() {
        let t = Date(timeIntervalSince1970: 100)
        var g = PinchTapGuard()
        g.pinchChanged(at: t)
        check(!g.allowsTap(at: t.addingTimeInterval(1)), "no tap while pinching")
        g.pinchEnded(at: t.addingTimeInterval(1))
        check(!g.allowsTap(at: t.addingTimeInterval(1.2)), "no tap right after")
        check(g.allowsTap(at: t.addingTimeInterval(1 + PinchTapGuard.cooldown + 0.01)), "taps work again after the cooldown")
    }
}
