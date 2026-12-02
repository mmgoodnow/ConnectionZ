import XCTest

final class NavigationTests: XCTestCase {
  func testSwitchingBetweenGamesAndStats() {
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launch()

    // A restored detail may be open at launch. Return to the puzzle list first.
    if !app.navigationBars["ConnectionZ"].waitForExistence(timeout: 2) {
      app.navigationBars.buttons.element(boundBy: 0).tap()
    }
    // Hide potentially long personal history sections before looking for Stats.
    for title in ["In Progress", "Streak Repair"] {
      let header = app.buttons[title]
      if header.exists && header.isHittable {
        header.tap()
      } else if app.staticTexts[title].exists && app.staticTexts[title].isHittable {
        app.staticTexts[title].tap()
      }
    }
    for _ in 0..<2 {
      open("Today's Game", in: app)
      XCTAssertTrue(app.staticTexts["Guesses"].waitForExistence(timeout: 15))
      back(in: app)
      open("Yesterday's Game", in: app)
      XCTAssertTrue(app.staticTexts["Guesses"].waitForExistence(timeout: 15))
      back(in: app)
      open("View Stats", in: app)
      XCTAssertTrue(app.staticTexts["Games Downloaded"].waitForExistence(timeout: 10))
      back(in: app)
      open("Yesterday's Game", in: app)
      XCTAssertTrue(app.staticTexts["Guesses"].waitForExistence(timeout: 15))
      back(in: app)
    }
  }

  private func open(_ title: String, in app: XCUIApplication) {
    let button = app.buttons[title]
    for _ in 0..<8 {
      if button.isHittable { break }
      if title == "View Stats" { app.swipeUp() } else { app.swipeDown() }
    }
    XCTAssertTrue(button.waitForExistence(timeout: 5))
    button.tap()
  }

  private func back(in app: XCUIApplication) {
    app.navigationBars.buttons.element(boundBy: 0).tap()
    XCTAssertTrue(app.navigationBars["ConnectionZ"].waitForExistence(timeout: 5))
  }
}
