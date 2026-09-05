import XCTest

/// Runs against a separately installed Meadow build on a fresh simulator.
/// No credentials, launch-time auth bypass, or modifications to the tour.
final class SignupFlowUITests: XCTestCase {
    /// Requires at least one image added to the review simulator's Photos library.
    @MainActor
    private func checkPhotoImportAndCrop(in app: XCUIApplication) {
        for shouldConfirm in [false, true] {
            app.buttons["signup.choosePhoto"].tap()
            let photo = app.images.matching(NSPredicate(format: "label BEGINSWITH 'Photo,'")).firstMatch
            XCTAssertTrue(photo.waitForExistence(timeout: 10), "Seed a photo into the simulator library. \(app.debugDescription)")
            // Photos uses virtual accessibility images whose hit-test returns
            // {-1,-1} on iOS 26. Tap the actual element's center, not a fixed
            // screen coordinate, so this still follows the system's layout.
            photo.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            XCTAssertTrue(app.buttons["Choose"].waitForExistence(timeout: 10), "The cropper should open after decoding")
            capture(shouldConfirm ? "07-photo-crop" : "06-photo-crop-cancel", app)
            app.buttons[shouldConfirm ? "Choose" : "Cancel"].tap()
        }

        XCTAssertTrue(app.buttons["signup.continue"].waitForExistence(timeout: 5))
        capture("08-photo-selected", app)
        let remove = app.buttons["signup.removePhoto"]
        if !remove.isHittable { app.swipeUp() }
        remove.tap()
        XCTAssertTrue(app.buttons["signup.choosePhoto"].exists)
        app.buttons["signup.choosePhoto"].tap()
        let photo = app.images.matching(NSPredicate(format: "label BEGINSWITH 'Photo,'")).firstMatch
        XCTAssertTrue(photo.waitForExistence(timeout: 10))
        photo.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(app.buttons["Choose"].waitForExistence(timeout: 10))
        app.buttons["Choose"].tap()
        app.buttons["signup.continue"].tap()
        XCTAssertTrue(app.buttons["signup.location"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testPersonalSignup() throws {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: "com.dnadarevic.Meadow")
        app.launch()
        XCTAssertTrue(app.buttons["Continue with email"].waitForExistence(timeout: 15))
        app.buttons["Continue with email"].tap()
        app.textFields["Email"].tap()
        app.textFields["Email"].typeText("signup-check@example.com")
        app.secureTextFields["Password"].tap()
        app.secureTextFields["Password"].typeText("local-test-only-123")
        app.buttons["Continue"].tap()

        let name = app.textFields["signup.name"]
        let handle = app.textFields["signup.handle"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["signup.continue"].isEnabled)
        capture("01-identity-empty", app)
        name.tap()
        name.typeText("Alex Morgan")
        XCTAssertEqual(handle.value as? String, "alexmorgan")
        handle.tap()
        handle.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 20))
        handle.typeText("music_by_alex")
        name.tap()
        name.typeText(" Jones")
        XCTAssertEqual(handle.value as? String, "music_by_alex", "Manual handles must stop following the name")
        app.buttons["signup.continue"].tap()

        XCTAssertTrue(app.buttons["signup.choosePhoto"].waitForExistence(timeout: 5))
        capture("02-photo-initials", app)
        app.buttons["signup.back"].tap()
        XCTAssertEqual(name.value as? String, "Alex Morgan Jones")
        XCTAssertEqual(handle.value as? String, "music_by_alex")
        capture("03-identity-filled", app)
        app.buttons["signup.continue"].tap()

        app.buttons["signup.choosePhoto"].tap()
        let cancel = app.buttons.matching(NSPredicate(format: "label == 'Cancel' OR label == 'Close'")).firstMatch
        XCTAssertTrue(cancel.waitForExistence(timeout: 10))
        cancel.tap()
        XCTAssertTrue(app.buttons["signup.secondary"].exists)
        app.buttons["signup.secondary"].tap()
        XCTAssertTrue(app.buttons["signup.location"].waitForExistence(timeout: 5))
        app.buttons["signup.back"].tap()
        checkPhotoImportAndCrop(in: app)
        capture("04-permissions", app)

        // A fresh install must not have requested either permission on launch.
        app.buttons["signup.location"].tap()
        let system = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let denyLocation = system.buttons["Don’t Allow"].exists
            ? system.buttons["Don’t Allow"] : system.buttons["Don't Allow"]
        XCTAssertTrue(denyLocation.waitForExistence(timeout: 5))
        denyLocation.tap()
        XCTAssertTrue(app.buttons["Open Settings"].waitForExistence(timeout: 5)
                      || app.buttons["signup.location"].label.contains("Settings"))

        let notifications = app.buttons["signup.notifications"]
        if !notifications.isHittable { app.swipeUp() }
        notifications.tap()
        let denyNotifications = system.buttons["Don’t Allow"].exists
            ? system.buttons["Don’t Allow"] : system.buttons["Don't Allow"]
        XCTAssertTrue(denyNotifications.waitForExistence(timeout: 5))
        denyNotifications.tap()
        capture("05-permissions-denied", app)
        XCTAssertTrue(app.buttons["signup.continue"].isEnabled)
        app.buttons["signup.continue"].tap()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "Denied permissions must not block account setup")
    }

    @MainActor
    private func capture(_ name: String, _ app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}