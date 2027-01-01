//
//  recipeasyUITests.swift
//  recipeasyUITests
//
//  Created by Simon Erlic on 2024-11-16.
//

import XCTest

final class recipeasyUITests: XCTestCase {

    override func setUpWithError() throws {
        // Put setup code here. This method is called before the invocation of each test method in the class.

        // In UI tests it is usually best to stop immediately when a failure occurs.
        continueAfterFailure = false

        // In UI tests it’s important to set the initial state - such as interface orientation - required for your tests before they run. The setUp method is a good place to do this.
    }

    override func tearDownWithError() throws {
        // Put teardown code here. This method is called after the invocation of each test method in the class.
    }

    @MainActor
    func testExample() throws {
        let app = XCUIApplication()
        app.launch()
    }

    @MainActor
    func testGenerateWithoutAPIKeyShowsSetupGate() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-UITestResetAPIKey"]
        app.launch()

        let continueButton = app.buttons["Continue"]
        if continueButton.waitForExistence(timeout: 3) {
            continueButton.tap()
        }

        XCTAssertTrue(app.navigationBars["Recipes"].waitForExistence(timeout: 5))
        app.buttons["Add"].tap()
        XCTAssertTrue(app.buttons["AI Generator"].waitForExistence(timeout: 3))
        app.buttons["AI Generator"].tap()

        let setupTitle = app.staticTexts["Unlock AI recipes"]
        XCTAssertTrue(setupTitle.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Subscribe"].exists)
        XCTAssertTrue(app.buttons["Add API key"].exists)
        XCTAssertFalse(app.buttons["Generate"].exists)
    }

    @MainActor
    func testManualEntryDoesNotInsertPlaceholderRecipe() throws {
        let app = XCUIApplication()
        app.launch()

        let continueButton = app.buttons["Continue"]
        if continueButton.waitForExistence(timeout: 3) {
            continueButton.tap()
        }

        XCTAssertTrue(app.navigationBars["Recipes"].waitForExistence(timeout: 5))
        app.buttons["Add"].tap()
        XCTAssertTrue(app.buttons["Manual Entry"].waitForExistence(timeout: 3))
        app.buttons["Manual Entry"].tap()
        XCTAssertTrue(app.navigationBars["New Recipe"].waitForExistence(timeout: 5))
        app.buttons["Cancel"].tap()

        XCTAssertTrue(app.navigationBars["Recipes"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Unfinished Recipe"].exists)
    }

    @MainActor
    func testLaunchPerformance() throws {
        if #available(macOS 10.15, iOS 13.0, tvOS 13.0, watchOS 7.0, *) {
            // This measures how long it takes to launch your application.
            measure(metrics: [XCTApplicationLaunchMetric()]) {
                XCUIApplication().launch()
            }
        }
    }
}
