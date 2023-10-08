import XCTest

/// Walks the one path of the app: connect the Mac, choose metrics, export.
final class NavigationSmokeTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = false
    }

    // MARK: The path

    @MainActor
    func testSetupLeadsFromConnectionToExportWithTheMainButton() {
        launch()
        XCTAssertEqual(step, "Step 1 of 3, Connect")
        XCTAssertEqual(element("mac-dashboard-address").label, "indexit.localhost:17840")
        XCTAssertEqual(mainAction.label, "Scan QR code")
        shot("01-connect")
        mainAction.tap()

        waitForStep("Step 2 of 3, Metrics")
        XCTAssertEqual(element("metrics-count").label, "8 of 8 selected")
        shot("02-metrics")
        app.buttons["metrics-done"].tap()

        waitForStep("Step 3 of 3, Export")
        XCTAssertEqual(mainAction.label, "Export to Mac")
        XCTAssertTrue(status(contains: "Ready to export").exists)
        shot("03-export")
        mainAction.tap()

        XCTAssertTrue(status(contains: "It’s on your Mac").waitForExistence(timeout: 10))
        XCTAssertFalse(element("setup-step").exists)
        XCTAssertEqual(mainAction.label, "Check for new records")
        XCTAssertTrue(app.staticTexts["indexit tui apple health --synced"].exists)
        shot("05-done")
        XCTAssertEqual(reveal(element("sent-sleepAnalysis")).value as? String, "612 records")
    }

    @MainActor
    func testMainActionIsVisibleWithoutScrollingOnEveryStep() {
        for (options, button) in [([], "main-action"), (["paired"], "metrics-done"), (["exported"], "main-action")] {
            launch(options)
            let action = app.buttons[button]
            XCTAssertTrue(action.waitForExistence(timeout: 5))
            XCTAssertTrue(action.isHittable)
            XCTAssertTrue(app.frame.contains(action.frame), "\(action.frame)")
        }
    }

    // MARK: Metrics

    @MainActor
    func testAllMetricsClearAndReturnWithOneTap() {
        launch(["paired"])
        let done = app.buttons["metrics-done"]
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Select all"].isEnabled)

        app.buttons["Deselect all"].tap()
        XCTAssertEqual(element("metrics-count").label, "0 of 8 selected")
        XCTAssertFalse(app.buttons["Deselect all"].isEnabled)
        XCTAssertFalse(done.isEnabled)
        XCTAssertEqual(done.label, "Choose at least one metric")
        shot("02-metrics-none")

        app.buttons["Select all"].tap()
        XCTAssertEqual(element("metrics-count").label, "8 of 8 selected")
        XCTAssertTrue(done.isEnabled)
    }

    @MainActor
    func testVitalsAndSleepChangeTogether() {
        launch(["paired"])
        XCTAssertTrue(app.buttons["Deselect all"].waitForExistence(timeout: 5))
        app.buttons["Deselect all"].tap()
        tapMetric("Heart rate")
        XCTAssertEqual(element("metrics-count").label, "2 of 8 selected")
        XCTAssertEqual(app.switches["Sleep"].value as? String, "1")
        tapMetric("Sleep")
        XCTAssertEqual(element("metrics-count").label, "0 of 8 selected")
        XCTAssertEqual(app.switches["Heart rate"].value as? String, "0")
    }

    @MainActor
    func testMetricsChangeOnAnEstablishedConnection() {
        launch(["exported"])
        element("open-metrics").tap()
        XCTAssertTrue(app.navigationBars["Metrics"].waitForExistence(timeout: 5))
        app.buttons["Deselect all"].tap()
        tapMetric("Weight")
        app.buttons["metrics-done"].tap()

        XCTAssertTrue(status(contains: "Your new choice isn’t on the Mac yet").waitForExistence(timeout: 5))
        XCTAssertEqual(element("open-metrics").value as? String, "Weight")
        XCTAssertEqual(mainAction.label, "Export to Mac")
        mainAction.tap()
        XCTAssertTrue(status(contains: "It’s on your Mac").waitForExistence(timeout: 10))
        XCTAssertTrue(reveal(element("sent-bodyMass")).exists)
        XCTAssertFalse(element("sent-sleepAnalysis").exists)
    }

    @MainActor
    func testEmptyChoiceLeadsBackToMetrics() {
        launch(["exported"])
        element("open-metrics").tap()
        XCTAssertTrue(app.buttons["Deselect all"].waitForExistence(timeout: 5))
        app.buttons["Deselect all"].tap()
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.buttons["Choose metrics"].waitForExistence(timeout: 5))
        app.buttons["Choose metrics"].tap()
        XCTAssertTrue(app.navigationBars["Metrics"].waitForExistence(timeout: 5))
    }

    // MARK: Period

    @MainActor
    func testPeriodChangesOnAnEstablishedConnection() {
        launch(["exported"])
        let month = element("period-range").label
        period("1 year").tap()
        XCTAssertNotEqual(element("period-range").label, month)
        XCTAssertEqual(mainAction.label, "Export to Mac")
        XCTAssertTrue(app.staticTexts["What is already on your Mac stays there."].exists)
        shot("06-period-changed")

        period("Since…").tap()
        XCTAssertTrue(element("period-start").waitForExistence(timeout: 5))
        period("All").tap()
        XCTAssertFalse(element("period-start").exists)
        XCTAssertEqual(element("period-range").label, "Everything iOS lets Octopus read")

        period("30 days").tap()
        XCTAssertEqual(mainAction.label, "Check for new records")
    }

    @MainActor
    func testPeriodChangesDuringAnExport() {
        launch(["exported", "slow"])
        mainAction.tap()
        let progress = element("export-progress")
        XCTAssertTrue(progress.waitForExistence(timeout: 5))
        XCTAssertTrue(status(contains: "8 metrics, last 30 days").exists)
        XCTAssertFalse(app.buttons["main-action"].exists)
        shot("04-exporting")

        // The running export switches to the new choice without a stop.
        period("2 years").tap()
        XCTAssertTrue(status(contains: "8 metrics, last 2 years").waitForExistence(timeout: 5))
        XCTAssertTrue(progress.exists)

        element("open-metrics").tap()
        reveal(app.switches["HRV · SDNN"])
        tapMetric("HRV · SDNN")
        app.buttons["metrics-done"].tap()
        XCTAssertTrue(status(contains: "7 metrics, last 2 years").waitForExistence(timeout: 5))
        XCTAssertTrue(progress.exists)

        app.buttons["stop-export"].tap()
        XCTAssertTrue(app.buttons["main-action"].waitForExistence(timeout: 5))
        XCTAssertTrue(status(contains: "Export paused").exists)
        XCTAssertFalse(status(contains: "Exporting").exists)
        XCTAssertTrue(period("2 years").isSelected)
        XCTAssertTrue(mainAction.isEnabled)
    }

    // MARK: Recovery

    @MainActor
    func testRejectedCodeExplainsTheNextStepAndRetrySucceeds() {
        launch(["reject-invitation"])
        mainAction.tap()
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "Create a new QR code"))
            .firstMatch.waitForExistence(timeout: 5))
        XCTAssertEqual(step, "Step 1 of 3, Connect")
        shot("07-code-rejected")
        mainAction.tap()
        waitForStep("Step 2 of 3, Metrics")
    }

    @MainActor
    func testUnreachableMacSaysWhatToDoAndRetrySucceeds() {
        launch(["exported", "outcome-waiting"])
        mainAction.tap()
        XCTAssertTrue(status(contains: "Can’t reach your Mac").waitForExistence(timeout: 10))
        XCTAssertTrue(status(contains: "start the receiver").exists)
        XCTAssertEqual(mainAction.label, "Try again")
        shot("08-mac-unreachable")
        mainAction.tap()
        XCTAssertTrue(status(contains: "It’s on your Mac").waitForExistence(timeout: 10))
    }

    @MainActor
    func testRevokedConnectionReturnsToScanningAndKeepsTheChoice() {
        launch(["exported", "outcome-rejected"])
        period("1 year").tap()
        mainAction.tap()
        XCTAssertTrue(status(contains: "Your Mac needs a new code").waitForExistence(timeout: 10))
        XCTAssertEqual(mainAction.label, "Connect again")
        mainAction.tap()
        waitForStep("Step 1 of 3, Connect")
        mainAction.tap()
        waitForStep("Step 3 of 3, Export")
        XCTAssertTrue(period("1 year").isSelected)
    }

    @MainActor
    func testEmptyExportDoesNotClaimDelivery() {
        launch(["exported", "outcome-empty"])
        XCTAssertTrue(status(contains: "Nothing to export").waitForExistence(timeout: 5))
        XCTAssertFalse(status(contains: "It’s on your Mac").exists)
        XCTAssertTrue(element("health-access-help").exists)
    }

    @MainActor
    func testHistoryLimitedByIOSIsShownNextToTheResult() {
        launch(["exported", "outcome-limited"])
        XCTAssertTrue(reveal(app.staticTexts["History limited by iOS"]).exists)
    }

    @MainActor
    func testUnreadableConnectionOffersRecovery() {
        launch(["paired", "saved-locked"])
        XCTAssertTrue(element("recovery").waitForExistence(timeout: 5))
        XCTAssertEqual(mainAction.label, "Try again")
        XCTAssertFalse(app.buttons["Connect again"].exists)

        launch(["paired", "saved-missing"])
        XCTAssertTrue(element("recovery").waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Try again"].exists)
        XCTAssertEqual(mainAction.label, "Connect again")
        mainAction.tap()
        app.alerts.buttons["Disconnect Mac"].tap()
        waitForStep("Step 1 of 3, Connect")
    }

    // MARK: Secondary screens

    @MainActor
    func testPreviewReadsAtOnceAndFollowsThePeriod() {
        launch()
        reveal(element("open-preview")).tap()
        XCTAssertTrue(app.navigationBars["On this iPhone"].waitForExistence(timeout: 5))
        let sleep = element("coverage-sleepAnalysis")
        XCTAssertTrue(sleep.waitForExistence(timeout: 15))
        let month = sleep.label
        shot("09-preview")
        period("1 year").tap()
        let changed = NSPredicate(format: "exists == true AND label != %@", month)
        wait(for: [expectation(for: changed, evaluatedWith: sleep)], timeout: 30)
        shot("09-preview-year")

        let night = app.buttons.containing(NSPredicate(format: "value BEGINSWITH %@", "Asleep for")).firstMatch
        reveal(night, attempts: 20).tap()
        XCTAssertTrue(app.navigationBars["Night"].waitForExistence(timeout: 5))
        shot("10-night")
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertFalse(element("preview-progress").exists)
        XCTAssertTrue(night.waitForExistence(timeout: 5))
    }

    @MainActor
    func testMacDetailsAndDisconnectConfirmation() {
        launch(["exported"])
        element("open-mac").tap()
        XCTAssertEqual(element("mac-address").value as? String, "192.0.2.1:17844")
        XCTAssertEqual(element("mac-transport").value as? String, "Local HTTPS")
        shot("11-mac")
        app.buttons["Certificate fingerprint"].tap()
        XCTAssertEqual(reveal(app.staticTexts["certificate-sha256"]).label,
                       Array(repeating: "9b269b269b269b26", count: 4).joined(separator: " "))

        reveal(app.buttons["disconnect-mac"]).tap()
        let confirmation = app.alerts["Disconnect this Mac?"]
        XCTAssertTrue(confirmation.waitForExistence(timeout: 5))
        confirmation.buttons["Cancel"].tap()
        reveal(app.buttons["disconnect-mac"]).tap()
        confirmation.buttons["Disconnect Mac"].tap()
        waitForStep("Step 1 of 3, Connect")
    }

    // MARK: Helpers

    @MainActor
    private func launch(_ options: [String] = []) {
        app = XCUIApplication(bundleIdentifier: "org.octolab.octopus.smoke")
        app.launchArguments = options.map { "--octopus-\($0)" }
        app.launch()
    }

    @MainActor
    private var mainAction: XCUIElement { app.buttons["main-action"] }

    @MainActor
    private var step: String {
        let step = element("setup-step")
        XCTAssertTrue(step.waitForExistence(timeout: 5))
        return step.label
    }

    @MainActor
    private func waitForStep(_ label: String) {
        let step = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label)).firstMatch
        XCTAssertTrue(step.waitForExistence(timeout: 5), label)
    }

    @MainActor
    private func element(_ id: String) -> XCUIElement {
        app.descendants(matching: .any)[id].firstMatch
    }

    @MainActor
    private func status(contains text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: "export-status")
            .matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    @MainActor
    private func period(_ title: String) -> XCUIElement {
        let segment = app.segmentedControls.buttons[title]
        XCTAssertTrue(segment.waitForExistence(timeout: 5), title)
        return segment
    }

    @MainActor
    private func tapMetric(_ title: String) {
        // The whole row reacts, so the title is as good a target as the mark.
        reveal(app.switches[title]).coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.5)).tap()
    }

    /// Scrolls until the element is clear of the pinned main button.
    @MainActor
    @discardableResult
    private func reveal(_ element: XCUIElement, attempts: Int = 8) -> XCUIElement {
        for _ in 0..<attempts {
            let bar = [mainAction, app.buttons["metrics-done"]].first(where: \.exists)?.frame.minY ?? app.frame.maxY
            if element.exists && element.isHittable && element.frame.midY < bar { return element }
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3)))
        }
        XCTAssertTrue(element.exists && element.isHittable, "Could not reveal \(element)")
        return element
    }

    @MainActor
    private func shot(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
