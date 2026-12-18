import AppKit
import Carbon
import XCTest

extension XCUIApplication {
  // The non-key preview can appear first in the accessibility hierarchy.
  var historyPanel: XCUIElement { dialogs["io.github.zacharyhuo.Vellune"].firstMatch }
}

@MainActor
final class CardPanelUITests: XCTestCase {
  private let app = XCUIApplication()

  private var cards: XCUIElementQuery { app.descendants(matching: .any).matching(identifier: "history-card") }
  private var panel: XCUIElement { app.historyPanel }

  private func launch(_ position: String, extra: [String] = []) throws {
    continueAfterFailure = false
    app.launchArguments = ["enable-testing", "cards-fixture=" + position] + extra
    app.launch()
    XCTAssertTrue(panel.waitForExistence(timeout: 8))
    XCTAssertTrue(cards.firstMatch.waitForExistence(timeout: 5))
    XCTAssertTrue(app.descendants(matching: .any)["card-settings"].exists)
  }

  @discardableResult
  private func capture(_ name: String, element: XCUIElement? = nil) -> XCUIScreenshot {
    let screenshot = (element ?? panel).screenshot()
    let shot = XCTAttachment(screenshot: screenshot)
    shot.name = "Vellune-" + name
    shot.lifetime = .keepAlways
    add(shot)
    return screenshot
  }

  override func tearDown() async throws {
    app.terminate()
    try await super.tearDown()
  }

  private func checkCardMargins() {
    let row = panel.scrollViews["card-history"].firstMatch
    XCTAssertTrue(row.waitForExistence(timeout: 3), panel.debugDescription)
    let frame = panel.frame
    XCTAssertEqual(row.frame.minX - frame.minX, 14, accuracy: 1)
    XCTAssertEqual(frame.maxX - row.frame.maxX, 14, accuracy: 1)
  }

  func testAllPlacements() throws {
    var frames: [String: CGRect] = [:]
    for position in ["center", "top", "bottom"] {
      try launch(position)
      capture(position)
      checkCardMargins()
      let rect = panel.frame
      frames[position] = rect
      XCTAssertGreaterThan(rect.width, 300)
      XCTAssertGreaterThan(rect.height, 240)
      XCTAssertGreaterThan(rect.width, rect.height)
      XCTAssertGreaterThan(cards.count, 1)
      let first = cards.element(boundBy: 0).frame
      let second = cards.element(boundBy: 1).frame
      XCTAssertEqual(first.minX - rect.minX, 14, accuracy: 1)
      XCTAssertGreaterThan(second.minX, first.minX)
      XCTAssertEqual(second.midY, first.midY, accuracy: 1)
      app.typeKey(.escape, modifierFlags: [])
      XCTAssertTrue(panel.waitForNonExistence(timeout: 3))
      app.terminate()
    }
    let center = try XCTUnwrap(frames["center"])
    XCTAssertLessThan(try XCTUnwrap(frames["top"]).midY, center.midY)
    XCTAssertGreaterThan(try XCTUnwrap(frames["bottom"]).midY, center.midY)
  }

  func testVerticalPlacementsKeepControlsOutsideTheList() throws {
    var frames: [String: CGRect] = [:]
    for position in ["center", "left", "right"] {
      try launch(position, extra: ["vertical-cards"])
      let search = panel.textFields["card-search-field"].firstMatch
      let menu = panel.popUpButtons["card-category-menu"].firstMatch
      let list = panel.scrollViews["card-history"].firstMatch
      XCTAssertTrue(search.waitForExistence(timeout: 3), panel.debugDescription)
      XCTAssertTrue(menu.waitForExistence(timeout: 3), panel.debugDescription)
      XCTAssertTrue(list.waitForExistence(timeout: 3), panel.debugDescription)
      XCTAssertLessThan(search.frame.maxX, menu.frame.minX)
      XCTAssertLessThanOrEqual(search.frame.maxY, list.frame.minY)
      let frame = panel.frame
      frames[position] = frame
      XCTAssertGreaterThan(frame.height, frame.width)
      let first = cards.element(boundBy: 0).frame
      let second = cards.element(boundBy: 1).frame
      XCTAssertEqual(first.minX, second.minX, accuracy: 1)
      XCTAssertGreaterThan(first.height, 48)
      XCTAssertLessThan(first.height, 100)
      XCTAssertGreaterThan(second.minY, first.maxY)
      var previous = frame.minX
      for name in ["card-clear", "card-settings", "card-pause", "card-quit"] {
        let action = panel.descendants(matching: .any)[name].firstMatch
        XCTAssertTrue(action.isHittable, panel.debugDescription)
        XCTAssertGreaterThan(action.frame.minX, previous)
        XCTAssertGreaterThanOrEqual(action.frame.minY, list.frame.maxY)
        previous = action.frame.maxX
      }
      capture("vertical-" + position)
      app.typeKey(.escape, modifierFlags: [])
      XCTAssertTrue(panel.waitForNonExistence(timeout: 3))
      app.terminate()
    }
    let center = try XCTUnwrap(frames["center"])
    let left = try XCTUnwrap(frames["left"])
    let right = try XCTUnwrap(frames["right"])
    XCTAssertLessThan(left.midX, center.midX)
    XCTAssertGreaterThan(right.midX, center.midX)
    XCTAssertEqual(left.midY, center.midY, accuracy: 1)
    XCTAssertEqual(right.midY, center.midY, accuracy: 1)
  }

  func testVerticalSearchAndCategoriesShareTheSameHistory() throws {
    try launch("left", extra: ["vertical-cards", "many-tabs"])
    let field = panel.textFields["card-search-field"].firstMatch
    let menu = panel.popUpButtons["card-category-menu"].firstMatch
    XCTAssertTrue(field.waitForExistence(timeout: 3))
    app.typeText("developer")
    let link = cards.matching(NSPredicate(format: "label CONTAINS %@", "developer.apple.com")).firstMatch
    let note = cards.matching(NSPredicate(format: "label CONTAINS %@", "tripod")).firstMatch
    XCTAssertTrue(note.waitForNonExistence(timeout: 4), panel.debugDescription)
    XCTAssertTrue(link.exists)
    XCTAssertEqual(field.value as? String, "developer")
    menu.click()
    let apps = app.menuItems["Development"].firstMatch
    XCTAssertTrue(apps.waitForExistence(timeout: 3), app.debugDescription)
    apps.click()
    XCTAssertEqual(field.value as? String, "developer")
    XCTAssertTrue(link.exists)
    app.typeKey(.escape, modifierFlags: [])
    XCTAssertTrue(field.exists && panel.exists)
    XCTAssertEqual(field.value as? String, "")
    XCTAssertEqual(cards.count, 1)
    capture("vertical-filter")
    app.typeKey("]", modifierFlags: .command)
    menu.click()
    let all = app.menuItems["All"].firstMatch
    XCTAssertTrue(all.waitForExistence(timeout: 3))
    all.click()
    XCTAssertTrue(note.waitForExistence(timeout: 4))
    app.typeKey("f", modifierFlags: .command)
    app.typeText("crescent")
    XCTAssertTrue(note.waitForNonExistence(timeout: 4))
    app.typeKey("1", modifierFlags: .command)
    XCTAssertTrue(panel.waitForNonExistence(timeout: 4))
    XCTAssertEqual(NSPasteboard.general.string(forType: .string), "Locate the crescent just above the western horizon.")
  }

  func testVerticalScrollAndMultiSelectionAtMinimumSize() throws {
    try launch("right", extra: ["vertical-cards", "compact-cards", "solid-cards", "batch-cards"])
    let field = panel.textFields["card-search-field"].firstMatch
    let settings = panel.buttons["card-settings"].firstMatch
    let header = field.frame
    let footer = settings.frame
    app.typeKey(.downArrow, modifierFlags: .command)
    let last = cards.matching(NSPredicate(format: "label BEGINSWITH %@", "Image, ")).firstMatch
    XCTAssertTrue(last.wait(for: \.isHittable, toEqual: true, timeout: 4), panel.debugDescription)
    XCTAssertTrue(last.isSelected)
    XCTAssertEqual(header, field.frame)
    XCTAssertEqual(footer, settings.frame)
    capture("vertical-end")
    app.typeKey(.upArrow, modifierFlags: .command)
    let note = cards.matching(NSPredicate(format: "label CONTAINS %@", "tripod")).firstMatch
    XCTAssertTrue(note.wait(for: \.isHittable, toEqual: true, timeout: 4))
    app.typeKey(.downArrow, modifierFlags: .shift)
    XCTAssertTrue(panel.buttons["batch-paste"].waitForExistence(timeout: 3))
    XCTAssertTrue(settings.isHittable)
    app.typeKey(.return, modifierFlags: [])
    XCTAssertTrue(panel.waitForNonExistence(timeout: 4))
    let result = try XCTUnwrap(NSPasteboard.general.string(forType: .string))
    XCTAssertTrue(result.hasPrefix("Observing the moon"))
    XCTAssertTrue(result.hasSuffix("\n#248B81"))
  }

  func testSwitchingBackRestoresTheHorizontalPanel() throws {
    try launch("bottom")
    let original = panel.frame

    func choose(_ title: String, in window: XCUIElement) {
      let option = window.descendants(matching: .any).matching(NSPredicate(
        format: "label == %@ OR title == %@ OR identifier == %@", title, title, title
      )).firstMatch
      XCTAssertTrue(option.waitForExistence(timeout: 4), window.debugDescription)
      option.click()
    }

    func reopen(_ settings: XCUIElement) {
      app.typeKey("w", modifierFlags: .command)
      XCTAssertTrue(settings.waitForNonExistence(timeout: 4))
      app.typeKey("c", modifierFlags: [.command, .shift])
      XCTAssertTrue(cards.firstMatch.waitForExistence(timeout: 4))
    }

    let settings = openSettings()
    selectPane("panel")
    choose("Vertical", in: settings)
    choose("Left", in: settings)
    capture("settings-vertical", element: settings)
    reopen(settings)
    XCTAssertTrue(panel.textFields["card-search-field"].waitForExistence(timeout: 3))
    let vertical = panel.frame
    XCTAssertLessThan(vertical.midX, original.midX)
    let second = openSettings()
    selectPane("panel")
    choose("Horizontal", in: second)
    reopen(second)
    XCTAssertTrue(panel.buttons["card-search-button"].waitForExistence(timeout: 3))
    XCTAssertEqual(panel.frame, original)
    let third = openSettings()
    selectPane("panel")
    choose("Vertical", in: third)
    reopen(third)
    XCTAssertEqual(panel.frame, vertical)
  }

  func testCardRowKeepsItsMarginsAtBothScrollLimits() throws {
    try launch("center")
    for _ in 0..<3 { app.typeKey(.rightArrow, modifierFlags: []) }
    let fourth = cards.matching(NSPredicate(format: "label CONTAINS %@", "crescent")).firstMatch
    XCTAssertTrue(fourth.isSelected, panel.debugDescription)
    XCTAssertEqual(panel.frame.maxX - fourth.frame.maxX, 14, accuracy: 1)
    capture("row-aligned")
    panel.scrollViews["card-history"].firstMatch.scroll(byDeltaX: -126, deltaY: 0)
    checkCardMargins()
    capture("row-middle")

    app.typeKey(.rightArrow, modifierFlags: .command)
    let last = cards.matching(NSPredicate(format: "label BEGINSWITH %@", "Image, ")).firstMatch
    XCTAssertTrue(last.waitForExistence(timeout: 4), panel.debugDescription)
    XCTAssertTrue(last.isSelected, panel.debugDescription)
    capture("row-end")
    checkCardMargins()
    XCTAssertEqual(panel.frame.maxX - last.frame.maxX, 14, accuracy: 1)

    app.typeKey(.leftArrow, modifierFlags: .command)
    let first = cards.matching(NSPredicate(format: "label CONTAINS %@", "tripod")).firstMatch
    XCTAssertTrue(first.waitForExistence(timeout: 4), panel.debugDescription)
    XCTAssertTrue(first.isSelected, panel.debugDescription)
    checkCardMargins()
    XCTAssertEqual(first.frame.minX - panel.frame.minX, 14, accuracy: 1)
  }

  func testLightCardEdgesAreSymmetric() throws {
    try checkMatchingFades(dark: false)
  }

  func testDarkCardEdgesAreSymmetric() throws {
    try checkMatchingFades(dark: true)
  }

  private func checkMatchingFades(dark: Bool) throws {
    let options = ["solid-cards", "paired-swatches"] + (dark ? ["dark-cards"] : [])
    try launch("center", extra: options)
    for _ in 0..<3 { app.typeKey(.rightArrow, modifierFlags: []) }
    panel.scrollViews["card-history"].firstMatch.scroll(byDeltaX: -126, deltaY: 0)
    checkCardMargins()

    // Compare raw samples before color conversion. The largest channel
    // difference gives a high-contrast signal on both light and dark panels.
    let shot = capture(dark ? "paired-swatches-dark" : "paired-swatches")
    let image = try XCTUnwrap(NSBitmapImageRep(data: shot.pngRepresentation))
    let scale = CGFloat(image.pixelsWide) / panel.frame.width
    func pixel(_ x: Int) -> [Int] {
      var samples = [Int](repeating: 0, count: image.samplesPerPixel)
      image.getPixel(&samples, atX: x, y: image.pixelsHigh / 2)
      return samples
    }
    func difference(_ a: [Int], _ b: [Int]) -> CGFloat {
      CGFloat(zip(a, b).map { abs($0 - $1) }.max() ?? 0)
    }

    let samples = (0...20).map { point in
      let x = Int((CGFloat(point) + 0.5) * scale)
      let value = pixel(x)
      let mirror = pixel(image.pixelsWide - 1 - x)
      XCTAssertLessThanOrEqual(difference(value, mirror), 4, "Inset \(point) pt")
      return value
    }
    let contrast = difference(samples[4], samples[20])
    XCTAssertGreaterThan(contrast, 64)
    XCTAssertLessThanOrEqual(difference(samples[7], samples[4]), 4)
    XCTAssertEqual(difference(samples[10], samples[4]) / contrast, 0.58, accuracy: 0.08)
    XCTAssertLessThanOrEqual(difference(samples[14], samples[20]), 4)
  }

  func testFilteredSwatchReturnsToTheFullInset() throws {
    try launch("center")
    app.typeKey(.rightArrow, modifierFlags: .command)
    app.typeKey("f", modifierFlags: .command)
    app.typeText("248B81")
    let color = cards.matching(NSPredicate(format: "label CONTAINS %@", "#248B81")).firstMatch
    XCTAssertTrue(color.waitForExistence(timeout: 4), panel.debugDescription)
    checkCardMargins()
    XCTAssertEqual(cards.count, 1)
    XCTAssertEqual(color.frame.minX - panel.frame.minX, 14, accuracy: 1)
    capture("filtered-swatch")
  }

  func testDarkChinesePanel() throws {
    try launch("center", extra: ["dark-cards", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"])
    capture("dark-zh")
    XCTAssertTrue(app.buttons["card-pause"].exists)
    XCTAssertTrue(app.buttons["card-quit"].exists)
    let window = openSettings()
    selectPane("panel")
    XCTAssertTrue(window.buttons["重置尺寸"].firstMatch.waitForExistence(timeout: 4), window.debugDescription)
    capture("zh-panel", element: window)
    selectPane("privacy")
    let lock = window.descendants(matching: .any)["require-unlock"].firstMatch
    XCTAssertTrue(lock.waitForExistence(timeout: 4), window.debugDescription)
    capture("zh-privacy", element: window)
  }

  func testVerticalPinReorderingUsesTheDropHeight() throws {
    try launch("center", extra: ["vertical-cards"])
    app.typeKey("p", modifierFlags: .option)
    app.typeKey(.downArrow, modifierFlags: [])
    app.typeKey("p", modifierFlags: .option)
    app.typeKey("[", modifierFlags: .command)
    let note = cards.matching(NSPredicate(format: "label CONTAINS %@", "tripod")).firstMatch
    let color = cards.matching(NSPredicate(format: "label CONTAINS %@", "#248B81")).firstMatch
    XCTAssertTrue(color.waitForExistence(timeout: 3), panel.debugDescription)
    XCTAssertEqual(cards.count, 2)
    XCTAssertLessThan(note.frame.midY, color.frame.midY)
    color.hover()
    let source = color.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
    // Upper right must insert before the note, even though it is right of center.
    let target = note.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.2))
    source.click(forDuration: 0.5, thenDragTo: target, withVelocity: .slow, thenHoldForDuration: 0.5)

    // The drop can return while the two rows are still crossing.
    let reordered = NSPredicate { _, _ in
      color.exists && note.exists && color.frame.maxY <= note.frame.minY
    }
    expectation(for: reordered, evaluatedWith: panel)
    waitForExpectations(timeout: 3)
    XCTAssertLessThan(color.frame.midY, note.frame.midY, panel.debugDescription)
    app.typeKey("]", modifierFlags: .command)
    XCTAssertLessThan(color.frame.midY, note.frame.midY)
  }

  func testVerticalActionsRemainWhenToolbarIsHidden() throws {
    try launch("center", extra: ["vertical-cards", "no-footer"])
    XCTAssertFalse(panel.buttons["card-preview"].exists)
    for name in ["card-clear", "card-settings", "card-pause", "card-quit"] {
      XCTAssertTrue(panel.descendants(matching: .any)[name].firstMatch.isHittable, panel.debugDescription)
    }
    app.typeKey(.space, modifierFlags: .control)
    let close = app.buttons["card-close-preview"].firstMatch
    XCTAssertTrue(close.waitForExistence(timeout: 3))
    close.click()
    XCTAssertTrue(cards.firstMatch.waitForExistence(timeout: 3))
  }

  func testVerticalDarkChinesePanel() throws {
    try launch("right", extra: ["vertical-cards", "dark-cards", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"])
    let menu = panel.popUpButtons["card-category-menu"].firstMatch
    XCTAssertTrue(menu.waitForExistence(timeout: 3))
    XCTAssertTrue(panel.textFields["card-search-field"].exists)
    capture("vertical-dark-zh")
    menu.click()
    let images = app.menuItems["图片"].firstMatch
    XCTAssertTrue(images.waitForExistence(timeout: 3), app.debugDescription)
    images.click()
    XCTAssertEqual(cards.count, 1)
    capture("vertical-images-zh")
  }

  func testPausePreviewAndClear() throws {
    try launch("center")
    checkPausePreviewAndClear()
  }

  func testVerticalPausePreviewAndClear() throws {
    try launch("center", extra: ["vertical-cards"])
    checkPausePreviewAndClear()
  }

  private func checkPausePreviewAndClear() {
    let pause = app.buttons["card-pause"]
    let initialLabel = pause.label
    pause.click()
    XCTAssertTrue(app.staticTexts["Paused"].waitForExistence(timeout: 3))
    XCTAssertNotEqual(pause.label, initialLabel)
    pause.click()
    XCTAssertTrue(app.staticTexts["Paused"].waitForNonExistence(timeout: 3))
    XCTAssertFalse(app.buttons["card-preview"].exists)
    let first = cards.firstMatch
    let original = first.frame
    first.hover()
    let close = app.buttons["card-close-preview"]
    XCTAssertTrue(close.waitForExistence(timeout: 3))
    XCTAssertEqual(first.frame, original)
    close.click()
    XCTAssertTrue(close.waitForNonExistence(timeout: 3))
    XCTAssertEqual(first.frame, original)
    app.descendants(matching: .any)["card-clear"].firstMatch.click()
    let confirm = app.buttons["confirmation-confirm"].firstMatch
    XCTAssertTrue(confirm.waitForExistence(timeout: 3))
    confirm.click()
    XCTAssertTrue(panel.waitForNonExistence(timeout: 4))
  }

  func testPreviewKeepsInspectedCardInView() throws {
    try launch("center")
    for _ in 0..<2 { app.typeKey(.rightArrow, modifierFlags: []) }
    app.typeKey(.space, modifierFlags: .control)
    let close = app.buttons["card-close-preview"]
    XCTAssertTrue(close.waitForExistence(timeout: 4), panel.debugDescription)
    let link = cards.matching(NSPredicate(format: "label CONTAINS %@", "Safari")).firstMatch
    XCTAssertTrue(link.waitForExistence(timeout: 3), panel.debugDescription)
    XCTAssertGreaterThanOrEqual(link.frame.minX, panel.frame.minX)
    let inspector = app.descendants(matching: .any)["vellune-preview"].firstMatch
    XCTAssertTrue(inspector.waitForExistence(timeout: 3))
    capture("preview", element: inspector)
    XCTAssertFalse(inspector.frame.intersects(panel.frame), app.debugDescription)
    XCTAssertLessThanOrEqual(link.frame.maxX, panel.frame.maxX)
    XCTAssertTrue(link.isSelected, panel.debugDescription)
  }

  func testInspectorFollowsDeliberateHoverAndKeyboardSelection() throws {
    try launch("center")
    app.typeKey(.space, modifierFlags: .control)
    let close = app.buttons["card-close-preview"]
    XCTAssertTrue(close.waitForExistence(timeout: 3))
    let first = cards.matching(NSPredicate(format: "label CONTAINS %@", "tripod")).firstMatch
    let second = cards.matching(NSPredicate(format: "label CONTAINS %@", "#248B81")).firstMatch
    XCTAssertTrue(first.isSelected, panel.debugDescription)
    second.hover()
    expectation(for: NSPredicate(format: "isSelected == true"), evaluatedWith: second)
    waitForExpectations(timeout: 3)
    app.typeKey(.leftArrow, modifierFlags: [])
    XCTAssertTrue(first.isSelected, panel.debugDescription)
    close.click()
    XCTAssertTrue(close.waitForNonExistence(timeout: 3))
    XCTAssertTrue(first.isSelected, panel.debugDescription)
  }

  func testPinAndDeleteFromPreviewAffectOnlyTheHoveredItem() throws {
    try launch("center", extra: ["vertical-cards", "-AppleLanguages", "(en)"])
    let item = cards.matching(NSPredicate(format: "label CONTAINS %@", "#248B81")).firstMatch
    let first = cards.matching(NSPredicate(format: "label CONTAINS %@", "tripod")).firstMatch
    item.hover()
    let pin = app.buttons["preview-pin"].firstMatch
    XCTAssertTrue(pin.waitForExistence(timeout: 3))
    pin.click()
    XCTAssertTrue(item.label.contains("Pinned"), item.debugDescription)
    app.buttons["preview-delete"].firstMatch.click()
    XCTAssertTrue(item.waitForNonExistence(timeout: 3))
    XCTAssertTrue(first.exists)
    XCTAssertFalse(pin.exists)
  }

  func testEditingAnImageChangesItsTitleAndKeepsTheBitmap() throws {
    try launch("center")
    panel.descendants(matching: .any)["Images"].firstMatch.click()
    let image = cards.firstMatch
    image.hover()
    let edit = app.buttons["edit-item"].firstMatch
    XCTAssertTrue(edit.waitForExistence(timeout: 4))
    XCTAssertTrue(app.buttons["copy-extracted-text"].firstMatch.isEnabled)
    edit.click()
    let title = app.textFields["card-alias"].firstMatch
    XCTAssertTrue(title.waitForExistence(timeout: 4))
    XCTAssertTrue(title.isEnabled)
    title.click()
    title.typeKey("a", modifierFlags: .command)
    title.typeText("Sample image title")
    app.buttons["save-item"].firstMatch.click()
    XCTAssertTrue(title.waitForNonExistence(timeout: 3))
    XCTAssertTrue(image.label.contains("Sample image title"))
    app.typeKey(.return, modifierFlags: [])
    XCTAssertTrue(panel.waitForNonExistence(timeout: 4))
    let data = try XCTUnwrap(NSPasteboard.general.data(forType: .tiff))
    XCTAssertNotNil(NSImage(data: data))
  }

  func testEditFromInspectorKeepsOriginalPayloadAndRestoresShortcuts() throws {
    try launch("center")
    app.typeKey(.space, modifierFlags: .control)
    let edit = app.buttons["edit-item"].firstMatch
    XCTAssertTrue(edit.waitForExistence(timeout: 4))
    edit.click()
    let title = app.textFields["card-alias"].firstMatch
    XCTAssertTrue(title.waitForExistence(timeout: 4), app.debugDescription)
    title.click()
    title.typeKey("a", modifierFlags: .command)
    title.typeText("Lunar checklist")
    XCTAssertEqual(title.value as? String, "Lunar checklist")
    XCTAssertTrue(app.buttons["save-item"].firstMatch.isEnabled)
    title.typeKey(.return, modifierFlags: .command)
    XCTAssertTrue(title.waitForNonExistence(timeout: 4), app.debugDescription)
    let renamed = cards.matching(NSPredicate(format: "label CONTAINS %@", "Lunar checklist")).firstMatch
    XCTAssertTrue(renamed.waitForExistence(timeout: 4), panel.debugDescription)
    app.typeKey("1", modifierFlags: .command)
    XCTAssertTrue(panel.waitForNonExistence(timeout: 4))
    XCTAssertTrue(try XCTUnwrap(NSPasteboard.general.string(forType: .string)).contains("tripod"))
  }

  func testCancellingCardMenuEditPreservesTheAliasAndReturnsFocusToSearch() throws {
    try launch("center")
    app.typeKey("f", modifierFlags: .command)
    let search = panel.textFields["card-search-field"]
    XCTAssertTrue(search.waitForExistence(timeout: 3))
    cards.firstMatch.rightClick()
    let action = app.menuItems["Edit…"].firstMatch
    XCTAssertTrue(action.waitForExistence(timeout: 4))
    action.click()
    let title = app.textFields["card-alias"].firstMatch
    XCTAssertTrue(title.waitForExistence(timeout: 4))
    title.click()
    title.typeKey("a", modifierFlags: .command)
    title.typeText("Discard this")
    XCTAssertEqual(title.value as? String, "Discard this")
    title.typeKey(.escape, modifierFlags: [])
    XCTAssertTrue(title.waitForNonExistence(timeout: 4))
    app.typeText("tripod")
    XCTAssertEqual(search.value as? String, "tripod")
    XCTAssertTrue(cards.matching(NSPredicate(format: "label CONTAINS %@", "tripod")).firstMatch.exists)
    XCTAssertFalse(cards.matching(NSPredicate(format: "label CONTAINS %@", "Discard this")).firstMatch.exists)
  }

  func testPreviewWaitsForHoverAndCanBeDismissed() throws {
    try launch("center")
    let close = app.buttons["card-close-preview"].firstMatch
    panel.buttons["card-search-button"].hover()
    app.typeKey(.rightArrow, modifierFlags: [])
    XCTAssertFalse(close.waitForExistence(timeout: 0.7), "Keyboard selection alone must not open a preview")
    cards.firstMatch.hover()
    XCTAssertTrue(close.waitForExistence(timeout: 3), app.debugDescription)
    close.click()
    XCTAssertTrue(close.waitForNonExistence(timeout: 3))
    XCTAssertFalse(close.waitForExistence(timeout: 0.7))
    cards.element(boundBy: 1).hover()
    XCTAssertTrue(close.waitForExistence(timeout: 3))
    app.typeKey(.escape, modifierFlags: [])
    XCTAssertTrue(panel.waitForNonExistence(timeout: 3))
  }

  func testCompactSolidAndSearch() throws {
    try launch("center", extra: ["solid-cards", "compact-cards"])
    capture("compact")
    checkCardMargins()
    app.buttons["card-search-button"].click()
    XCTAssertTrue(panel.textFields["card-search-field"].waitForExistence(timeout: 3), app.debugDescription)
    capture("compact-search")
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

  func testSearchOpensWithoutMovingTabsWhenTheyAlreadyFit() throws {
    try launch("center")
    let button = panel.buttons["card-search-button"]
    let field = panel.textFields["card-search-field"]
    let group = panel.descendants(matching: .tabGroup)["card-categories"]
    let all = group.descendants(matching: .tab)["All"]
    let settings = panel.buttons["card-settings"]
    XCTAssertTrue(all.waitForExistence(timeout: 3))
    XCTAssertFalse(field.exists)
    XCTAssertEqual(group.descendants(matching: .tab).count, 6, panel.debugDescription)
    let start = all.frame.minX
    let nativeWidth = group.frame.width
    let controls = settings.frame
    let pinned = group.descendants(matching: .tab)["Pinned"]
    let clear = panel.descendants(matching: .any)["card-clear"].firstMatch
    XCTAssertEqual(button.frame.width, button.frame.height, accuracy: 2)
    XCTAssertGreaterThanOrEqual(start - button.frame.maxX, 10)
    let firstWidth = all.frame.width
    XCTAssertEqual((start + pinned.frame.maxX) / 2, panel.frame.midX, accuracy: 2)
    XCTAssertEqual(pinned.frame.maxX - start, nativeWidth, accuracy: 3)
    app.typeKey("f", modifierFlags: .command)
    XCTAssertTrue(field.waitForExistence(timeout: 3), panel.debugDescription)
    app.typeText("moon")
    let unrelated = cards.matching(NSPredicate(format: "label CONTAINS %@", "#248B81")).firstMatch
    XCTAssertTrue(unrelated.waitForNonExistence(timeout: 4), panel.debugDescription)
    XCTAssertEqual(field.value as? String, "moon", panel.debugDescription)
    XCTAssertEqual(all.frame.minX, start, accuracy: 2)
    XCTAssertEqual(all.frame.width, firstWidth, accuracy: 1)
    XCTAssertLessThan(pinned.frame.maxX, clear.frame.minX)
    XCTAssertLessThanOrEqual(field.frame.maxX, all.frame.minX)
    XCTAssertEqual(settings.frame.minX, controls.minX, accuracy: 1)
    XCTAssertTrue(cards.matching(NSPredicate(format: "label CONTAINS %@", "tripod")).firstMatch.exists)
    capture("search")
    app.typeKey(.escape, modifierFlags: [])
    XCTAssertTrue(field.waitForNonExistence(timeout: 3))
    XCTAssertTrue(panel.exists)
    XCTAssertEqual(all.frame.minX, start, accuracy: 2)
    app.typeKey(.escape, modifierFlags: [])
    XCTAssertTrue(panel.waitForNonExistence(timeout: 3))
  }

  func testDraggingTheTabSelectionFiltersTheSameHistory() throws {
    try launch("center")
    let tabs = panel.descendants(matching: .tabGroup)["card-categories"]
    let all = tabs.descendants(matching: .tab)["All"]
    let links = tabs.descendants(matching: .tab)["Links"]
    XCTAssertTrue(all.waitForExistence(timeout: 3), panel.debugDescription)
    let initialFrame = tabs.frame
    let middle = CGVector(dx: 0.5, dy: 0.5)
    all.coordinate(withNormalizedOffset: middle).click(
      forDuration: 0.3, thenDragTo: links.coordinate(withNormalizedOffset: middle),
      withVelocity: .slow, thenHoldForDuration: 0.2
    )
    XCTAssertTrue(cards.matching(NSPredicate(format: "label CONTAINS %@", "tripod")).firstMatch
      .waitForNonExistence(timeout: 3), panel.debugDescription)
    XCTAssertEqual(cards.count, 1)
    XCTAssertTrue(cards.firstMatch.label.contains("developer.apple.com"))
    XCTAssertEqual(tabs.frame.width, initialFrame.width, accuracy: 1)
    XCTAssertEqual(tabs.frame.midX, initialFrame.midX, accuracy: 1)
    capture("tab-drag")
    all.click()
    XCTAssertTrue(cards.matching(NSPredicate(format: "label CONTAINS %@", "tripod")).firstMatch
      .waitForExistence(timeout: 3))
  }

  func testTypingAndDirectPasteWithoutAccessibility() throws {
    _ = try disposableDirectory(".build-products")
    try launch("center", extra: ["typing-cards", "-AppleLanguages", "(en)"])
    let pasteboard = NSPasteboard.general
    let before = pasteboard.changeCount
    let open = app.buttons["Open Settings…"].firstMatch
    let cancel = app.buttons["Cancel"].firstMatch

    app.typeKey(.return, modifierFlags: .control)
    XCTAssertTrue(open.waitForExistence(timeout: 4), app.debugDescription)
    cancel.click()
    XCTAssertTrue(open.waitForNonExistence(timeout: 3))
    XCTAssertEqual(pasteboard.changeCount, before)

    app.typeKey("c", modifierFlags: [.command, .shift])
    XCTAssertTrue(cards.firstMatch.waitForExistence(timeout: 4))
    app.typeKey(.return, modifierFlags: .option)
    XCTAssertTrue(open.waitForExistence(timeout: 4), app.debugDescription)
    cancel.click()
    XCTAssertTrue(open.waitForNonExistence(timeout: 3))
    XCTAssertTrue(try XCTUnwrap(pasteboard.string(forType: .string)).contains("tripod"))
  }

  func testCustomShortcutsOpenSearchPauseAndConfirmClear() throws {
    func assigned(_ action: String, _ code: Int) -> [String] {
      ["-KeyboardShortcuts_\(action)",
       #""{\"carbonKeyCode\":\#(code),\"carbonModifiers\":\#(cmdKey | optionKey)}""#]
    }
    try launch("center", extra: assigned("search", kVK_ANSI_J) + assigned("pauseRecording", kVK_ANSI_K)
      + assigned("clearHistory", kVK_ANSI_L))
    let field = panel.textFields["card-search-field"]
    app.typeKey("f", modifierFlags: .command)
    XCTAssertFalse(field.exists)
    app.typeKey("j", modifierFlags: [.command, .option])
    XCTAssertTrue(field.waitForExistence(timeout: 3), panel.debugDescription)
    app.typeKey("k", modifierFlags: [.command, .option])
    XCTAssertTrue(app.staticTexts["Paused"].waitForExistence(timeout: 3))
    app.typeKey("k", modifierFlags: [.command, .option])
    XCTAssertTrue(app.staticTexts["Paused"].waitForNonExistence(timeout: 3))
    let confirm = app.buttons["confirmation-confirm"].firstMatch
    app.typeKey(.delete, modifierFlags: [.command, .option])
    XCTAssertFalse(confirm.exists)
    app.typeKey("l", modifierFlags: [.command, .option])
    XCTAssertTrue(confirm.waitForExistence(timeout: 3), app.debugDescription)
    app.typeKey(.escape, modifierFlags: [])
    XCTAssertTrue(confirm.waitForNonExistence(timeout: 3))
    XCTAssertTrue(cards.firstMatch.exists)
  }

  func testTabsTightenBeforeScrollingWithSearchClosed() throws {
    try launch("center")
    let all = panel.descendants(matching: .any)["All"].firstMatch
    let pinned = panel.descendants(matching: .any)["Pinned"].firstMatch
    let group = panel.descendants(matching: .tabGroup)["card-categories"]
    let initialWidth = group.frame.width
    let shortWidth = all.frame.width
    let longWidth = pinned.frame.width
    let edge = panel.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5))
      .withOffset(CGVector(dx: -1, dy: 0))
    edge.click(forDuration: 0.3, thenDragTo: edge.withOffset(CGVector(dx: -350, dy: 0)),
               withVelocity: .slow, thenHoldForDuration: 0.2)
    XCTAssertFalse(panel.textFields["card-search-field"].exists)
    // Short labels hit the native minimum before longer ones do.
    XCTAssertLessThan(group.frame.width, initialWidth - 48)
    XCTAssertLessThan(all.frame.width, shortWidth)
    XCTAssertLessThan(pinned.frame.width, longWidth - 7)
    XCTAssertEqual(pinned.frame.maxX - all.frame.minX, group.frame.width, accuracy: 3)
    XCTAssertTrue(all.isHittable && pinned.isHittable, panel.debugDescription)
    XCTAssertGreaterThanOrEqual(all.frame.minX, panel.buttons["card-search-button"].frame.maxX)
    XCTAssertLessThanOrEqual(pinned.frame.maxX, panel.descendants(matching: .any)["card-clear"].firstMatch.frame.minX)
    let compactWidth = group.frame.width
    app.typeKey("f", modifierFlags: .command)
    XCTAssertTrue(panel.textFields["card-search-field"].waitForExistence(timeout: 3))
    app.typeKey(.escape, modifierFlags: [])
    XCTAssertTrue(panel.textFields["card-search-field"].waitForNonExistence(timeout: 3))
    XCTAssertEqual(group.frame.width, compactWidth, accuracy: 1)
    capture("tight-tabs")
    let viewport = panel.scrollViews.containing(.tabGroup, identifier: "card-categories").firstMatch
    XCTAssertLessThanOrEqual(pinned.frame.maxX, viewport.frame.maxX + 1, panel.debugDescription)
  }

  func testManyShortAppGroupsRemainReachableWithoutClippingTheLastTab() throws {
    try launch("center", extra: ["many-tabs"])
    let tabs = panel.descendants(matching: .tabGroup)["card-categories"]
    let viewport = panel.scrollViews.containing(.tabGroup, identifier: "card-categories").firstMatch
    let first = tabs.descendants(matching: .tab)["All"]
    let last = tabs.descendants(matching: .tab)["设计"]
    let controls = panel.buttons["card-settings"].frame
    XCTAssertEqual(tabs.descendants(matching: .tab).count, 20)
    XCTAssertGreaterThan(tabs.frame.width, viewport.frame.width)
    XCTAssertTrue(first.isHittable)
    app.typeKey("[", modifierFlags: .command)
    XCTAssertTrue(cards.matching(NSPredicate(format: "label CONTAINS %@", "tripod")).firstMatch
      .waitForNonExistence(timeout: 4))
    XCTAssertEqual(cards.count, 1)
    XCTAssertTrue(cards.firstMatch.label.contains("developer.apple.com"))
    XCTAssertTrue(last.isHittable)
    XCTAssertEqual(last.frame.maxX - first.frame.minX, tabs.frame.width, accuracy: 3)
    XCTAssertLessThanOrEqual(last.frame.maxX, viewport.frame.maxX + 1)
    app.typeKey("f", modifierFlags: .command)
    XCTAssertTrue(panel.textFields["card-search-field"].waitForExistence(timeout: 3))
    XCTAssertLessThanOrEqual(last.frame.maxX, viewport.frame.maxX + 1)
    XCTAssertTrue(last.isHittable)
    XCTAssertEqual(panel.buttons["card-settings"].frame.minX, controls.minX, accuracy: 1)
    app.typeKey("]", modifierFlags: .command)
    XCTAssertTrue(cards.matching(NSPredicate(format: "label CONTAINS %@", "tripod")).firstMatch
      .waitForExistence(timeout: 4))
    XCTAssertTrue(first.isHittable)
    XCTAssertGreaterThanOrEqual(first.frame.minX, viewport.frame.minX - 1)
  }

  func testOverflowScrollsToTheChosenTabAndKeepsToolsFixed() throws {
    try launch("center", extra: ["compact-cards"])
    let tools = panel.buttons["card-settings"]
    let original = tools.frame.minX
    app.typeKey("f", modifierFlags: .command)
    XCTAssertTrue(panel.textFields["card-search-field"].waitForExistence(timeout: 3))
    app.typeKey("[", modifierFlags: .command)
    let pinned = panel.descendants(matching: .any)["Pinned"].firstMatch
    XCTAssertTrue(panel.descendants(matching: .any)["card-empty"].firstMatch.waitForExistence(timeout: 3))
    XCTAssertTrue(pinned.isHittable, panel.debugDescription)
    XCTAssertLessThanOrEqual(pinned.frame.maxX, panel.descendants(matching: .any)["card-clear"].firstMatch.frame.minX)
    XCTAssertEqual(tools.frame.minX, original, accuracy: 1)
    capture("overflow")
    let viewport = panel.scrollViews.containing(.tabGroup, identifier: "card-categories").firstMatch
    XCTAssertLessThanOrEqual(pinned.frame.maxX, viewport.frame.maxX + 1, panel.debugDescription)
    app.typeKey("]", modifierFlags: .command)
    XCTAssertTrue(cards.firstMatch.waitForExistence(timeout: 3))
    XCTAssertTrue(panel.descendants(matching: .any)["All"].firstMatch.isHittable)
    XCTAssertTrue(tools.isHittable)
  }

  func testShortcutsAndTabEditorAreDiscoverable() throws {
    try launch("center")
    let window = openSettings()
    selectPane("shortcuts")
    for action in ["popup", "search", "pauseRecording", "clearHistory", "clearHistoryAll", "pin", "delete", "togglePreview"] {
      XCTAssertTrue(window.descendants(matching: .any)["shortcut-" + action].firstMatch.waitForExistence(timeout: 3),
                    window.debugDescription)
    }
    capture("settings-shortcuts", element: window)
    selectPane("panel")
    let tabs = window.buttons["manage-tabs"].firstMatch
    XCTAssertTrue(tabs.waitForExistence(timeout: 3))
    tabs.click()
    let add = app.buttons["add-tab"].firstMatch
    XCTAssertTrue(add.waitForExistence(timeout: 3), app.debugDescription)
    add.click()
    let name = app.textFields["tab-name"].firstMatch
    XCTAssertTrue(name.waitForExistence(timeout: 3))
    name.click()
    name.typeText("Workspace")
    let save = app.buttons["save-tab"].firstMatch
    XCTAssertFalse(save.isEnabled)
    let choose = app.descendants(matching: .any)["tab-running-app"].firstMatch
    choose.click()
    let finder = app.menuItems["Finder"].firstMatch
    XCTAssertTrue(finder.waitForExistence(timeout: 4), app.debugDescription)
    finder.click()
    XCTAssertTrue(app.descendants(matching: .any)["tab-source"].firstMatch.waitForExistence(timeout: 3))
    XCTAssertTrue(save.isEnabled)
    capture("edit-tab", element: window)
    save.click()
    XCTAssertTrue(app.checkBoxes["Workspace"].firstMatch.waitForExistence(timeout: 3), app.debugDescription)
    capture("settings-tabs", element: window)
    app.buttons["finish-tabs"].firstMatch.click()
    app.typeKey("w", modifierFlags: [.command])
    XCTAssertTrue(window.waitForNonExistence(timeout: 4))
    app.typeKey("c", modifierFlags: [.command, .shift])
    XCTAssertTrue(cards.firstMatch.waitForExistence(timeout: 4), app.debugDescription)
    let workspace = panel.descendants(matching: .any)["Workspace"].firstMatch
    XCTAssertTrue(workspace.waitForExistence(timeout: 4), panel.debugDescription)
    workspace.click()
    let file = cards.matching(NSPredicate(format: "label CONTAINS %@", "Finder")).firstMatch
    XCTAssertTrue(file.waitForExistence(timeout: 4), panel.debugDescription)
    XCTAssertEqual(cards.count, 1)
    capture("custom-tab")
    panel.descendants(matching: .any)["All"].firstMatch.click()
    XCTAssertTrue(cards.matching(NSPredicate(format: "label CONTAINS %@", "tripod")).firstMatch.waitForExistence(timeout: 4))
  }

  func testPanelResizesInBothDirections() throws {
    try launch("center")
    let size = panel.frame.size
    let right = panel.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5))
      .withOffset(CGVector(dx: -1, dy: 0))
    right.click(forDuration: 0.3, thenDragTo: right.withOffset(CGVector(dx: -108, dy: 0)),
                withVelocity: .slow, thenHoldForDuration: 0.2)
    XCTAssertLessThan(panel.frame.width, size.width - 48)
    let bottom = panel.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 1))
      .withOffset(CGVector(dx: 0, dy: -1))
    bottom.click(forDuration: 0.3, thenDragTo: bottom.withOffset(CGVector(dx: 0, dy: 80)),
                 withVelocity: .slow, thenHoldForDuration: 0.2)
    XCTAssertGreaterThan(panel.frame.height, size.height + 30)
  }

  private func openSettings() -> XCUIElement {
    app.buttons["card-settings"].click()
    let window = app.children(matching: .any).matching(identifier: "vellune-settings").firstMatch
    XCTAssertTrue(window.waitForExistence(timeout: 5), app.debugDescription)
    return window
  }

  private func selectPane(_ title: String) {
    let tab = app.descendants(matching: .any)["settings-" + title].firstMatch
    guard tab.waitForExistence(timeout: 3) else {
      return XCTFail("Missing \(title) in the settings sidebar. \(app.debugDescription)")
    }
    tab.click()
  }

  func testSettingsSidebarStaysBesideTheDetailAsTheWindowResizes() throws {
    try launch("center")
    let window = openSettings()
    let initial = window.frame
    var previous = CGFloat.zero
    for name in ["general", "panel", "appearance", "shortcuts", "storage", "ignore", "privacy", "advanced"] {
      let row = window.descendants(matching: .any)["settings-" + name].firstMatch
      XCTAssertTrue(row.waitForExistence(timeout: 3), window.debugDescription)
      XCTAssertGreaterThan(row.frame.midY, previous)
      XCTAssertLessThan(row.frame.maxX, window.frame.midX)
      previous = row.frame.midY
    }
    selectPane("general")
    app.typeKey(.downArrow, modifierFlags: [])
    let details = window.buttons["manage-tabs"].firstMatch
    XCTAssertTrue(details.waitForExistence(timeout: 3))
    XCTAssertFalse(window.descendants(matching: .any)["history-view-style"].firstMatch.exists)
    let edge = window.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5))
      .withOffset(CGVector(dx: -1, dy: 0))
    edge.click(forDuration: 0.3, thenDragTo: edge.withOffset(CGVector(dx: -90, dy: 0)),
               withVelocity: .slow, thenHoldForDuration: 0.2)
    XCTAssertLessThan(window.frame.width, initial.width - 30)
    XCTAssertGreaterThan(details.frame.minX, window.descendants(matching: .any)["settings-panel"].firstMatch.frame.maxX)
    XCTAssertLessThanOrEqual(details.frame.maxX, window.frame.maxX)
    selectPane("storage")
    XCTAssertTrue(window.descendants(matching: .any)["history-size"].firstMatch.waitForExistence(timeout: 3))
    capture("settings-storage", element: window)
    selectPane("advanced")
    XCTAssertTrue(window.descendants(matching: .any)["clear-on-quit"].firstMatch.waitForExistence(timeout: 3))
    capture("settings-advanced", element: window)
  }

  func testLanguageChangesSettingsAndHistoryWithoutRelaunching() throws {
    try launch("center", extra: ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"])
    let window = openSettings()
    let language = window.descendants(matching: .any)["settings-language"].firstMatch
    XCTAssertTrue(language.waitForExistence(timeout: 3), window.debugDescription)
    language.click()
    app.menuItems["简体中文"].firstMatch.click()
    let quit = window.buttons["settings-quit"].firstMatch
    XCTAssertTrue(quit.waitForExistence(timeout: 3))
    XCTAssertEqual(quit.label, "退出 Vellune")
    selectPane("panel")
    XCTAssertTrue(window.buttons["重置尺寸"].firstMatch.waitForExistence(timeout: 3), window.debugDescription)
    app.typeKey("w", modifierFlags: .command)
    app.typeKey("c", modifierFlags: [.command, .shift])
    XCTAssertTrue(panel.descendants(matching: .any)["图片"].firstMatch.waitForExistence(timeout: 3))
    panel.buttons["card-settings"].click()
    selectPane("general")
    quit.click()
    XCTAssertTrue(app.wait(for: .notRunning, timeout: 5))
  }

  func testAppearanceAndRecordingControls() throws {
    try launch("center", extra: ["-AppleLanguages", "(en)"])
    let window = openSettings()
    selectPane("appearance")
    let blue = window.buttons["accent-blue"].firstMatch
    XCTAssertTrue(blue.waitForExistence(timeout: 3))
    blue.click()
    XCTAssertTrue(blue.isSelected)
    XCTAssertTrue(window.descendants(matching: .any)["accent-custom"].firstMatch.exists)
    XCTAssertFalse(window.descendants(matching: .any)["Menu bar icon"].exists)
    selectPane("ignore")
    XCTAssertTrue(window.descendants(matching: .any)["ignore-running-app"].firstMatch.waitForExistence(timeout: 3))
    XCTAssertFalse(window.descendants(matching: .any)["Pasteboard types"].exists)
    selectPane("advanced")
    XCTAssertTrue(window.descendants(matching: .any)["clear-on-quit"].firstMatch.waitForExistence(timeout: 3))
    XCTAssertFalse(window.descendants(matching: .any)["Scripting"].exists)
    selectPane("panel")
    XCTAssertTrue(window.descendants(matching: .any)["typing-accessibility"].firstMatch.waitForExistence(timeout: 3))
  }

  func testSettingsEntryAndPrivacyOptions() throws {
    try launch("center")
    let window = openSettings()
    capture("settings-general", element: window)
    selectPane("panel")
    XCTAssertTrue(window.buttons["Reset size"].firstMatch.waitForExistence(timeout: 4), window.debugDescription)
    capture("settings-panel", element: window)
    selectPane("privacy")
    let lock = window.descendants(matching: .any)["require-unlock"].firstMatch
    XCTAssertTrue(lock.waitForExistence(timeout: 4), window.debugDescription)
    XCTAssertTrue(lock.isEnabled)
    let keychain = window.descendants(matching: .any)["keychain-history"].firstMatch
    XCTAssertTrue(keychain.exists)
    // The fixture store is in-memory and must never be migrated.
    XCTAssertFalse(keychain.isEnabled)
    capture("settings-privacy", element: window)
    selectPane("ignore")
    let running = window.descendants(matching: .any)["ignore-running-app"].firstMatch
    XCTAssertTrue(running.waitForExistence(timeout: 4), window.debugDescription)
    capture("settings-ignore", element: window)
  }

  func testHiddenMenuIconKeepsTheGlobalShortcutAvailable() throws {
    try launch("center")
    let status = app.statusItems["vellune-status"].firstMatch
    XCTAssertTrue(status.waitForExistence(timeout: 3))
    let window = openSettings()
    selectPane("appearance")
    let toggle = window.descendants(matching: .any)["show-menu-icon"].firstMatch
    XCTAssertTrue(toggle.waitForExistence(timeout: 4), window.debugDescription)
    capture("settings-appearance", element: window)
    let originalWidth = status.frame.width
    XCTAssertEqual(status.title, "Vellune")
    window.descendants(matching: .any)["show-recent-copy"].firstMatch.click()
    XCTAssertGreaterThan(status.frame.width, originalWidth)
    XCTAssertEqual(status.title, "Vellune")
    toggle.click()
    XCTAssertTrue(status.waitForNonExistence(timeout: 4), app.debugDescription)
    app.typeKey("w", modifierFlags: .command)
    XCTAssertTrue(window.waitForNonExistence(timeout: 4))
    app.typeKey("c", modifierFlags: [.command, .shift])
    XCTAssertTrue(cards.firstMatch.waitForExistence(timeout: 4), app.debugDescription)
    XCTAssertFalse(status.exists)
  }

  func testIgnoreSourceFromACard() throws {
    try launch("center")
    cards.firstMatch.rightClick()
    let action = app.menuItems["Ignore copies from this app…"].firstMatch
    XCTAssertTrue(action.waitForExistence(timeout: 4), app.debugDescription)
    action.click()
    let confirm = app.buttons["ignore-confirm"].firstMatch
    XCTAssertTrue(confirm.waitForExistence(timeout: 4), app.debugDescription)
    confirm.click()
    XCTAssertTrue(confirm.waitForNonExistence(timeout: 4))
    let original = cards.matching(NSPredicate(format: "label CONTAINS %@", "tripod")).firstMatch
    XCTAssertTrue(original.exists)
    let window = openSettings()
    selectPane("ignore")
    let source = window.descendants(matching: .any)["excluded-source"].firstMatch
    XCTAssertTrue(source.waitForExistence(timeout: 4), window.debugDescription)
    capture("excluded-app", element: window)
  }

  func testEditCustomDelayAndCancelImmediateHistoryRemoval() throws {
    try launch("center")
    let window = openSettings()
    selectPane("privacy")

    func choose(_ title: String, in popup: XCUIElement) {
      XCTAssertTrue(popup.wait(for: \.isHittable, toEqual: true, timeout: 4), window.debugDescription)
      popup.click()
      let item = app.menuItems[title].firstMatch
      XCTAssertTrue(item.waitForExistence(timeout: 4), app.debugDescription)
      item.click()
    }

    let system = window.popUpButtons["clipboard-expiry"].firstMatch
    choose("Custom…", in: system)
    let seconds = app.textFields.firstMatch
    XCTAssertTrue(seconds.waitForExistence(timeout: 4), app.debugDescription)
    seconds.typeText("45")
    // macOS also exposes the alert buttons in a virtual Touch Bar. Exercise
    // the editor's default action from the focused field, then the cancel key.
    seconds.typeKey(.return, modifierFlags: [])
    XCTAssertTrue(seconds.waitForNonExistence(timeout: 3))
    XCTAssertTrue(system.title == "45 seconds" || system.value as? String == "45 seconds", window.debugDescription)
    let history = window.popUpButtons["history-expiry"].firstMatch
    choose("After 5 minutes", in: history)
    let remove = app.buttons["Apply and remove"].firstMatch
    XCTAssertTrue(remove.waitForExistence(timeout: 4), window.debugDescription)
    app.typeKey(.escape, modifierFlags: [])
    XCTAssertTrue(remove.waitForNonExistence(timeout: 3))
    XCTAssertTrue(history.title == "Off" || history.value as? String == "Off", window.debugDescription)
  }

  func testFilterFilesAndCopyImage() throws {
    try launch("center")
    let files = panel.descendants(matching: .any)["Files"].firstMatch
    XCTAssertTrue(files.waitForExistence(timeout: 3), panel.debugDescription)
    files.click()
    let file = cards.matching(NSPredicate(format: "label CONTAINS %@", "Finder")).firstMatch
    XCTAssertTrue(file.waitForExistence(timeout: 4))
    XCTAssertEqual(cards.count, 1)
    panel.descendants(matching: .any)["Images"].firstMatch.click()
    let image = cards.matching(NSPredicate(format: "label CONTAINS %@", "Preview")).firstMatch
    XCTAssertTrue(image.waitForExistence(timeout: 4))
    XCTAssertEqual(cards.count, 1)
    capture("images")
    app.typeKey("1", modifierFlags: .command)
    XCTAssertTrue(panel.waitForNonExistence(timeout: 4))
    let data = try XCTUnwrap(NSPasteboard.general.data(forType: .tiff))
    XCTAssertNotNil(NSImage(data: data))
  }

  func testUnpinningTheLastMatchPreservesTheClipboard() throws {
    try launch("center")
    app.typeKey("p", modifierFlags: .option)
    let pinned = panel.descendants(matching: .any)["Pinned"].firstMatch
    XCTAssertTrue(pinned.waitForExistence(timeout: 3))
    pinned.click()
    let note = cards.matching(NSPredicate(format: "label CONTAINS %@", "tripod")).firstMatch
    XCTAssertTrue(note.waitForExistence(timeout: 3), panel.debugDescription)
    XCTAssertEqual(cards.count, 1)
    app.typeKey("p", modifierFlags: .option)
    XCTAssertTrue(note.waitForNonExistence(timeout: 3))
    XCTAssertEqual(cards.count, 0)
    let clipboard = NSPasteboard.general
    clipboard.clearContents()
    clipboard.setString("Kept outside the panel", forType: .string)
    app.typeKey(.return, modifierFlags: [])
    XCTAssertEqual(clipboard.string(forType: .string), "Kept outside the panel")
    panel.descendants(matching: .any)["All"].firstMatch.click()
    XCTAssertTrue(note.waitForExistence(timeout: 3))
  }

  func testSelectionOrder() throws {
    try launch("bottom", extra: ["batch-cards"])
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
