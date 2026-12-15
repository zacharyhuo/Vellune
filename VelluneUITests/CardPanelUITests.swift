import AppKit
import XCTest

@MainActor
final class CardPanelUITests: XCTestCase {
  private let app = XCUIApplication()

  private var cards: XCUIElementQuery { app.descendants(matching: .any).matching(identifier: "history-card") }
  private var panel: XCUIElement { app.dialogs.firstMatch }

  private func launch(_ position: String, extra: [String] = []) throws {
    continueAfterFailure = false
    app.launchArguments = ["enable-testing", "cards-fixture=" + position] + extra
    app.launch()
    XCTAssertTrue(panel.waitForExistence(timeout: 8))
    XCTAssertTrue(cards.firstMatch.waitForExistence(timeout: 5))
    XCTAssertTrue(app.descendants(matching: .any)["card-settings"].exists)
  }

  private func capture(_ name: String) {
    let shot = XCTAttachment(screenshot: panel.screenshot())
    shot.name = "Vellune-" + name
    shot.lifetime = .keepAlways
    add(shot)
  }

  override func tearDown() async throws {
    app.terminate()
    try await super.tearDown()
  }

  func testAllPlacements() throws {
    for position in ["center", "left", "right", "top", "bottom"] {
      try launch(position)
      capture(position)
      let rect = panel.frame
      XCTAssertGreaterThan(rect.width, 300)
      XCTAssertGreaterThan(rect.height, 240)
      let vertical = position == "left" || position == "right"
      if vertical {
        XCTAssertGreaterThan(rect.height, rect.width)
      } else {
        XCTAssertGreaterThan(rect.width, rect.height)
      }
      if cards.count > 1 {
        let first = cards.element(boundBy: 0).frame
        let second = cards.element(boundBy: 1).frame
        if vertical {
          XCTAssertGreaterThan(second.minY, first.minY)
        } else {
          XCTAssertGreaterThan(second.minX, first.minX)
        }
      }
      app.typeKey(.escape, modifierFlags: [])
      XCTAssertTrue(panel.waitForNonExistence(timeout: 3))
      app.terminate()
    }
  }

  func testCompactSolidAndSearch() throws {
    try launch("center", extra: ["solid-cards", "compact-cards"])
    capture("compact")
    app.typeText("crescent")
    let predicate = NSPredicate(format: "label CONTAINS %@", "crescent")
    XCTAssertTrue(cards.matching(predicate).firstMatch.waitForExistence(timeout: 4))
    let oldFirst = cards.matching(NSPredicate(format: "label CONTAINS %@", "tripod")).firstMatch
    XCTAssertTrue(oldFirst.waitForNonExistence(timeout: 4))
    app.typeKey("1", modifierFlags: .command)
    XCTAssertTrue(panel.waitForNonExistence(timeout: 4))
    XCTAssertEqual(NSPasteboard.general.string(forType: .string),
                   "Locate the crescent just above the western horizon.")
  }

  func testSelectionOrder() throws {
    try launch("bottom")
    app.typeKey(.rightArrow, modifierFlags: [.shift])
    XCTAssertTrue(app.buttons["batch-paste"].waitForExistence(timeout: 4))
    capture("selection")
    app.typeKey(.return, modifierFlags: [])
    XCTAssertTrue(panel.waitForNonExistence(timeout: 4))
    let string = try XCTUnwrap(NSPasteboard.general.string(forType: .string))
    XCTAssertTrue(string.hasPrefix("Observing the moon"))
    XCTAssertTrue(string.hasSuffix("\n#248B81"))
  }
}
