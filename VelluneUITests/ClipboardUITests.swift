import AppKit
import Carbon
import XCTest

// swiftlint:disable file_length
// swiftlint:disable type_body_length
@MainActor
private struct HistoryItemQuery {
  let query: XCUIElementQuery

  var allElementsBoundByIndex: [XCUIElement] {
    query.allElementsBoundByIndex
  }

  subscript(title: String) -> XCUIElement {
    query.matching(
      NSPredicate(format: "label == %@ OR label BEGINSWITH %@", title, "\(title), ")
    ).firstMatch
  }
}

@MainActor
final class ClipboardUITests: XCTestCase {
  let app = XCUIApplication()
  let pasteboard = NSPasteboard.general

  let copy1 = UUID().uuidString
  let copy2 = UUID().uuidString
  let copy3 = UUID().uuidString

  let image1 = NSImage(named: "NSAddTemplate")!
  let image2 = NSImage(named: "NSBluetoothTemplate")!

  private let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  private var file1: URL { folder.appendingPathComponent("file1.txt") }
  private var file2: URL { folder.appendingPathComponent("file2.txt") }

  let rtf1 = NSAttributedString(string: "foo").rtf(
    from: NSRange(0...2),
    documentAttributes: [:]
  )
  let rtf2 = NSAttributedString(string: "bar").rtf(
    from: NSRange(0...2),
    documentAttributes: [:]
  )

  let html1 = "<a href='#'>foo</a>".data(using: .utf8)
  let html2 = "<a href='#'>bar</a>".data(using: .utf8)

  private var items: HistoryItemQuery {
    HistoryItemQuery(
      query: app.descendants(matching: .any).matching(identifier: "history-card")
    )
  }

  var itemTitles: [String] {
    items.allElementsBoundByIndex
      .sorted(by: { $0.frame.minX < $1.frame.minX })
      .compactMap { $0.label.components(separatedBy: ", ").first }
  }

  override func setUp() async throws {
    try await super.setUp()
    continueAfterFailure = false

    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    try "Hello world".write(to: file1, atomically: true, encoding: .utf8)
    try "Hello world".write(to: file2, atomically: true, encoding: .utf8)

    app.launchArguments.append("enable-testing")
    setKeyboardShortcut("popup", keyCode: kVK_ANSI_C, modifiers: cmdKey | shiftKey)
    setKeyboardShortcut("pin", keyCode: kVK_ANSI_P, modifiers: optionKey)
    setKeyboardShortcut("delete", keyCode: kVK_Delete, modifiers: optionKey)
    setKeyboardShortcut("togglePreview", keyCode: kVK_Space, modifiers: controlKey)
    app.launch()

    copyToClipboard(copy2)
    copyToClipboard(copy1)
  }

  override func tearDown() async throws {
    try await super.tearDown()

    app.terminate()
    try? FileManager.default.removeItem(at: folder)
  }

  func testPopupWithHotkey() throws {
    popUpWithHotkey()
    assertExists(items[copy1])
    assertExists(items[copy2])
  }

  func testCloseWithHotkey() throws {
    popUpWithMouse()
    assertExists(items[copy1])
    simulatePopupHotkey()
    assertNotExists(items[copy1])
  }

  func testPopupWithMenubar() {
    popUpWithMouse()
    assertExists(items[copy1])
    assertExists(items[copy2])
  }

  func testNewCopyIsAdded() {
    popUpWithMouse()
    let copy3 = UUID().uuidString
    copyToClipboard(copy3)
    assertExists(items[copy3])
    app.typeKey(.escape, modifierFlags: [])
    popUpWithMouse()
    assertExists(items[copy2])
  }

  func testSearch() {
    popUpWithMouse()
    search(copy2)
    assertSearchFieldValue(copy2)
    assertExists(items[copy2])
    assertNotExists(items[copy1])
  }

  func testSearchFiles() {
    copyToClipboard(file2)
    copyToClipboard(file1)
    popUpWithMouse()
    search(file2.lastPathComponent)
    assertExists(items[file2.absoluteString.removingPercentEncoding!])
    assertNotExists(items[file1.absoluteString.removingPercentEncoding!])
  }

  func testCopyWithClick() {
    popUpWithMouse()
    scrollIntoViewIfNeeded(items[copy2].firstMatch)
    hoverAndClick(items[copy2].firstMatch)
    assertPopupDismissed()
    assertPasteboardStringEquals(copy2)
  }

  func testCopyWithEnter() {
    popUpWithMouse()
    scrollIntoViewIfNeeded(items[copy2].firstMatch)
    hover(items[copy2].firstMatch)
    app.typeKey(.enter, modifierFlags: [])
    assertPopupDismissed()
    assertPasteboardStringEquals(copy2)
  }

  func testCopyWithCommandShortcut() {
    popUpWithMouse()
    app.typeKey("2", modifierFlags: [.command])
    assertPasteboardStringEquals(copy2)
  }

  func testSearchAndCopyWithCommandShortcut() {
    popUpWithMouse()
    search(copy2)
    app.typeKey("1", modifierFlags: [.command])
    assertPasteboardStringEquals(copy2)
  }

  func testCopyImage() {
    copyToClipboard(image2)
    copyToClipboard(image1)
    popUpWithMouse()
    let allItems = items.allElementsBoundByIndex
    guard allItems.count > 1 else {
      XCTFail("Expected at least 2 history items, found \(allItems.count)")
      return
    }
    scrollIntoViewIfNeeded(allItems[1])
    hoverAndClick(allItems[1])
    assertPasteboardDataCountEquals(image2.tiffRepresentation!.count, forType: .tiff)
  }

  func testOCRRecognizesTextInImage() {
    copyToClipboard(textImage("Lighthouse"))
    popUpWithMouse()
    assertImageFound(bySearching: "lighthouse")
  }

  func testOCRCopiesRecognizedTextFromSidePanel() {
    copyToClipboard(textImage("Lighthouse"))
    popUpWithMouse()

    let imageItem = items.query.matching(NSPredicate(format: "label BEGINSWITH %@", "Image, ")).firstMatch
    assertExists(imageItem)
    hover(imageItem)

    app.typeKey(.space, modifierFlags: .control)
    let copyTextButton = app.buttons["copy-extracted-text"].firstMatch
    XCTAssertTrue(copyTextButton.waitForExistence(timeout: 3), "Side panel has no copy extracted text button")
    expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: copyTextButton)
    waitForExpectations(timeout: 15)
    let before = pasteboard.changeCount
    copyTextButton.click()
    XCTAssertNotEqual(pasteboard.changeCount, before, app.debugDescription)
    XCTAssertEqual(pasteboard.string(forType: .string), "Lighthouse", app.debugDescription)
    // A lazy strip can preserve the current image's position when OCR inserts a card to its left.
    app.typeKey(.leftArrow, modifierFlags: .command)
    XCTAssertTrue(items["Lighthouse"].waitForExistence(timeout: 4), app.debugDescription)
    XCTAssertEqual(itemTitles.first, "Lighthouse")
  }

  func testCopyFile() {
    copyToClipboard(file2)
    copyToClipboard(file1)
    popUpWithMouse()

    XCTAssertEqual(Array(itemTitles.prefix(2)), [
      file1.absoluteString.removingPercentEncoding!,
      file2.absoluteString.removingPercentEncoding!
    ])
    scrollIntoViewIfNeeded(items[file2.absoluteString.removingPercentEncoding!].firstMatch)
    hoverAndClick(items[file2.absoluteString.removingPercentEncoding!].firstMatch)
    assertPasteboardStringEquals(file2.absoluteString, forType: .fileURL)
  }

  func testCopyRTF() {
    copyToClipboard(rtf2, .rtf)
    popUpWithHotkey()
    closePopupByClickingOutside()
    copyToClipboard(rtf1, .rtf)
    popUpWithHotkey()
    XCTAssertEqual(Array(itemTitles.prefix(2)), ["foo", "bar"])
    scrollIntoViewIfNeeded(items["bar"].firstMatch)
    hoverAndClick(items["bar"].firstMatch)
    XCTAssertEqual(pasteboard.data(forType: .rtf), rtf2)
  }

  func testCopyHTML() {
    copyToClipboard(html2, .html)
    copyToClipboard(html1, .html)
    popUpWithMouse()
    XCTAssertEqual(Array(itemTitles.prefix(2)), ["foo", "bar"])
    scrollIntoViewIfNeeded(items["bar"].firstMatch)
    hoverAndClick(items["bar"].firstMatch)
    assertPasteboardDataEquals(html2, forType: .html)
  }

  func testDownArrow() {
    popUpWithMouse()
    app.typeKey(.downArrow, modifierFlags: [])
    app.typeKey(.enter, modifierFlags: [])
    assertPopupDismissed()
    assertPasteboardStringEquals(copy2)
  }

  func testUpArrow() {
    popUpWithMouse()
    app.typeKey(.downArrow, modifierFlags: [])
    app.typeKey(.upArrow, modifierFlags: [])
    app.typeKey(.enter, modifierFlags: [])
    assertPopupDismissed()
    assertPasteboardStringEquals(copy1)
  }

  func testControlJ() {
    popUpWithMouse()
    app.typeKey("j", modifierFlags: [.control])
    app.typeKey(.return, modifierFlags: [])
    assertPopupDismissed()
    assertPasteboardStringEquals(copy2)
  }

  func testControlK() {
    popUpWithMouse()
    app.typeKey("j", modifierFlags: [.control])
    app.typeKey("k", modifierFlags: [.control])
    app.typeKey(.return, modifierFlags: [])
    assertPopupDismissed()
    assertPasteboardStringEquals(copy1)
  }

  func testDeleteEntry() {
    popUpWithMouse()
    app.typeKey(.delete, modifierFlags: [.option])
    assertNotExists(items[copy1])

    app.typeKey(.escape, modifierFlags: [])
    popUpWithMouse()
    assertNotExists(items[copy1])
  }

  func testDeleteEntryDuringSearch() {
    popUpWithMouse()
    search(copy2)
    app.typeKey(.delete, modifierFlags: [.option])
    assertNotExists(items[copy2])

    app.typeKey(.escape, modifierFlags: [])
    assertNotExists(app.textFields["card-search-field"].firstMatch)
    app.typeKey(.escape, modifierFlags: [])
    assertPopupDismissed()
    popUpWithMouse()
    assertNotExists(items[copy2])
  }

  func testClear() {
    popUpWithMouse()
    scrollIntoViewIfNeeded(items[copy2].firstMatch)
    pin(copy2)
    hoverAndClick(app.buttons["card-clear"].firstMatch)
    confirmClear()
    popUpWithMouse()
    assertNotExists(items[copy1])
    assertExists(items[copy2])
  }

  func testClearDuringSearch() {
    popUpWithMouse()
    search(copy2)
    assertExists(items[copy2])
    assertNotExists(items[copy1])
    // Exercise the history command while the search field has its own
    // Clear button. The button paths are tested in testClear and testClearAll.
    app.typeKey(.delete, modifierFlags: [.command, .option])
    confirmClear()
    popUpWithMouse()
    assertNotExists(items[copy1])
    assertNotExists(items[copy2])
  }

  func testClearAll() {
    popUpWithMouse()
    scrollIntoViewIfNeeded(items[copy2].firstMatch)
    pin(copy2)
    XCUIElement.perform(withKeyModifiers: [.shift]) {
      hoverAndClick(app.buttons["card-clear-all"].firstMatch)
    }
    confirmClear()
    popUpWithMouse()
    assertNotExists(items[copy1])
    assertNotExists(items[copy2])
  }

  func testPin() {
    popUpWithMouse()
    scrollIntoViewIfNeeded(items[copy2].firstMatch)
    pin(copy2)
    XCTAssertEqual(Array(itemTitles.prefix(2)), [copy2, copy1])

    app.typeKey(.escape, modifierFlags: [])
    popUpWithMouse()
    XCTAssertEqual(Array(itemTitles.prefix(2)), [copy2, copy1])
  }

  func testPinDuringSearch() {
    popUpWithMouse()
    search(copy2)
    scrollIntoViewIfNeeded(items[copy2].firstMatch)
    pin(copy2)
    assertSearchFieldValue("")
    XCTAssertEqual(Array(itemTitles.prefix(2)), [copy2, copy1])
  }

  func testUnpin() {
    popUpWithMouse()
    scrollIntoViewIfNeeded(items[copy2].firstMatch)
    pin(copy2)
    pin(copy2)
    XCTAssertEqual(Array(itemTitles.prefix(2)), [copy1, copy2])
  }

  func testReorderPinsByDragging() {
    popUpWithMouse()
    pin(copy1)
    pin(copy2)
    XCTAssertEqual(Array(itemTitles.prefix(2)), [copy1, copy2])

    drag(items[copy2].firstMatch, before: items[copy1].firstMatch)
    XCTAssertEqual(Array(itemTitles.prefix(2)), [copy2, copy1])

    app.typeKey(.escape, modifierFlags: [])
    popUpWithMouse()
    XCTAssertEqual(Array(itemTitles.prefix(2)), [copy2, copy1])
  }

  func testDragInPinnedTabReordersTheSameCardsInAll() {
    popUpWithMouse()
    pin(copy1)
    pin(copy2)
    app.dialogs.firstMatch.descendants(matching: .any)["Pinned"].firstMatch.click()
    assertExists(items[copy2])
    drag(items[copy2], before: items[copy1])
    XCTAssertEqual(itemTitles, [copy2, copy1])
    app.dialogs.firstMatch.descendants(matching: .any)["All"].firstMatch.click()
    XCTAssertEqual(itemTitles, [copy2, copy1])
  }

  func testRemoveLastWordFromSearchWithControlW() {
    popUpWithMouse()
    search("foo bar")
    app.typeKey("w", modifierFlags: [.control])
    assertSearchFieldValue("foo ")
  }

  func testPasteToSearch() {
    popUpWithMouse()
    focusSearch()
    app.typeKey("v", modifierFlags: [.command])
    waitForSearch()
    assertSearchFieldValue(copy1)
    assertExists(items[copy1])
    assertNotExists(items[copy2])
  }

  func testDisablesOnOptionClickingMenubarIcon() {
    XCUIElement.perform(withKeyModifiers: .option) {
      clickStatusItem()
    }

    let copy3 = UUID().uuidString
    let copy4 = UUID().uuidString
    copyToClipboard(copy3)
    copyToClipboard(copy4)

    popUpWithMouse()
    assertNotExists(items[copy3])
    assertNotExists(items[copy4])

    app.typeKey(.escape, modifierFlags: [])
    XCUIElement.perform(withKeyModifiers: .option) {
      clickStatusItem()
    }
  }

  func testDisablesOnlyForNextCopyOnOptionShiftClickingMenubarIcon() {
    XCUIElement.perform(withKeyModifiers: [.option, .shift]) {
      clickStatusItem()
    }

    let copy3 = UUID().uuidString
    let copy4 = UUID().uuidString
    copyToClipboard(copy3)
    copyToClipboard(copy4)

    popUpWithMouse()
    assertNotExists(items[copy3])
    assertExists(items[copy4])
  }

  func testCreatesNewCopyOnEnterWhenSearchResultsAreEmpty() {
    popUpWithMouse()
    search("foo bar")
    app.typeKey(.return, modifierFlags: [])
    XCTAssertEqual(pasteboard.string(forType: .string), "foo bar")
    assertExists(items["foo bar"])
  }

  func testOpenAndClose() throws {
    XCUIElement.perform(withKeyModifiers: [.command, .shift]) {
      simulatePopupHotkey()
      waitUntilPoppedUp()
    }
    // Releasing the modifiers after one press leaves the panel open.
    waitUntilPoppedUp()
    simulatePopupHotkey()
    assertPopupDismissed()
  }

  private func cycle(_ count: Int) {
    XCUIElement.perform(withKeyModifiers: [.command, .shift]) {
      simulatePopupHotkey()
      waitUntilPoppedUp()
      for _ in 1..<count {
        simulatePopupHotkey()
      }
    }
    assertPopupDismissed()
  }

  func testOpenAndSelectSecondItem() throws {
    cycle(2)
    assertPasteboardStringEquals(copy2)
  }

  func testOpenAndSelectThirdItem() throws {
    copyToClipboard(copy3)
    cycle(3)
    assertPasteboardStringEquals(copy2)
  }

  func testOpenAndSelectThirdItemRepeatedPress() throws {
    copyToClipboard(copy3)
    // Only a trusted local runner can send repeated down events without
    // intervening up events. XCTest handles rapid repeats on hosted runners.
    guard CGPreflightPostEventAccess() else {
      XCUIElement.perform(withKeyModifiers: [.command, .shift]) {
        simulatePopupHotkey()
        waitUntilPoppedUp()
        simulatePopupHotkey()
        simulatePopupHotkey()
      }
      assertPopupDismissed()
      assertPasteboardStringEquals(copy2)
      return
    }

    // Simulate the popup hotkey press (Cmd + Shift + C).
    let cDown = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_ANSI_C), keyDown: true)!
    cDown.flags = [.maskCommand, .maskShift]
    cDown.post(tap: .cghidEventTap)

    waitUntilPoppedUp()

    // Press C 2 more times while keeping the modifier keys pressed
    cDown.post(tap: .cghidEventTap)
    cDown.post(tap: .cghidEventTap)

    // Release all modifiers keys and assert that the popup closes.
    let modifiersUp = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_Shift), keyDown: false)!
    modifiersUp.flags = []
    modifiersUp.post(tap: .cghidEventTap)

    assertPopupDismissed()
    assertPasteboardStringEquals(copy2)
  }

  func testTogglePopupAndCloseOnClickOutside() {
    popUpWithHotkey()

    closePopupByClickingOutside()
    assertNotExists(items[copy1])

    // Assert that the hotkeys still work
    popUpWithHotkey()

    simulatePopupHotkey()
    assertPopupDismissed()
  }

  private func popUpWithHotkey() {
    simulatePopupHotkey()
    waitUntilPoppedUp()
  }

  // KeyboardShortcuts persists JSON strings in UserDefaults.standard. Passing them
  // as launch arguments places them in the isolated, higher-priority NSArgumentDomain.
  private func setKeyboardShortcut(_ name: String, keyCode: Int, modifiers: Int) {
    app.launchArguments.append(contentsOf: [
      "-KeyboardShortcuts_\(name)",
      #""{\"carbonKeyCode\":\#(keyCode),\"carbonModifiers\":\#(modifiers)}""#
    ])
  }

  // The live suite opens a centered panel with room above it.
  private func closePopupByClickingOutside() {
    let popup = app.dialogs.firstMatch
    XCTAssertTrue(popup.exists)
    popup.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0))
      .withOffset(CGVector(dx: 0, dy: -40))
      .click()
    assertPopupDismissed()
  }

  private func popUpWithMouse() {
    clickStatusItem()
    waitUntilPoppedUp()
  }

  private func clickStatusItem() {
    // Use XCTest's authorized event path. Calling AXUIElement directly from
    // the runner requires a separate, unrelated Accessibility permission.
    let item = app.statusItems.firstMatch
    if item.exists, item.isHittable {
      item.click()
      return
    }
    let labeled = app.descendants(matching: .any).matching(NSPredicate(
      format: "identifier == %@ OR label BEGINSWITH %@", "vellune-status", "Vellune — clipboard history"
    )).firstMatch
    guard labeled.waitForExistence(timeout: 3) else {
      return XCTFail("Vellune has no status item. \(app.debugDescription)")
    }
    labeled.click()
  }

  private func simulatePopupHotkey() {
    app.typeKey("c", modifierFlags: [.command, .shift])
  }

  private func waitUntilPoppedUp() {
    if !app.dialogs.firstMatch.waitForExistence(timeout: 3) {
      XCTFail("Vellune did not pop up. \(app.debugDescription)")
    }
  }

  private func assertPopupDismissed() {
    if !app.dialogs.firstMatch.waitForNonExistence(timeout: 3) {
      XCTFail("Vellune did not dismiss. \(app.debugDescription)")
    }
  }

  private func copyToClipboard(_ content: String) {
    pasteboard.clearContents()
    pasteboard.setString(content, forType: .string)
    waitTillClipboardCheck()
  }

  private func copyToClipboard(_ content: NSImage) {
    pasteboard.clearContents()
    pasteboard.setData(content.tiffRepresentation, forType: .tiff)
    waitTillClipboardCheck()
  }

  private func textImage(_ text: String) -> NSImage {
    let string = NSAttributedString(string: text, attributes: [
      .font: NSFont.boldSystemFont(ofSize: 48),
      .foregroundColor: NSColor.black
    ])
    let size = NSSize(width: string.size().width + 40, height: string.size().height + 40)
    return NSImage(size: size, flipped: false) { rect in
      NSColor.white.setFill()
      rect.fill()
      string.draw(at: NSPoint(x: 20, y: 20))
      return true
    }
  }

  private func assertImageFound(bySearching text: String) {
    let imageItem = items.query.matching(NSPredicate(format: "label BEGINSWITH %@", "Image, ")).firstMatch
    for _ in 0..<5 {
      search(text)
      if imageItem.waitForExistence(timeout: 2) {
        break
      }
      app.typeKey("w", modifierFlags: [.control])
      sleep(2)
    }
    XCTAssertTrue(imageItem.exists, "No image found by searching \"\(text)\"")
    XCTAssertEqual(items.allElementsBoundByIndex.count, 1)
  }

  private func copyToClipboard(_ content: URL) {
    pasteboard.clearContents()
    pasteboard.setData(content.dataRepresentation, forType: .fileURL)
    // Force a read before the next write so file URLs are published in order.
    pasteboard.string(forType: .fileURL)
    waitTillClipboardCheck()
  }

  private func copyToClipboard(_ content: Data?, _ type: NSPasteboard.PasteboardType) {
    pasteboard.clearContents()
    pasteboard.setData(content, forType: type)
    waitTillClipboardCheck()
  }

  // Allow a full 500 ms polling interval plus scheduler latency.
  private func waitTillClipboardCheck() {
    usleep(800_000)
  }

  private func pin(_ title: String) {
    hover(items[title].firstMatch)
    app.typeKey("p", modifierFlags: [.option])
    usleep(1_500_000)
  }

  private func drag(_ element: XCUIElement, before target: XCUIElement) {
    hover(element)
    let source = element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
    let destination = target.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.5))
    source.click(forDuration: 0.5, thenDragTo: destination, withVelocity: .slow, thenHoldForDuration: 0.5)
    usleep(500_000)
  }

  private func hoverAndClick(_ element: XCUIElement) {
    let coordinate = element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
    coordinate.hover()
    usleep(200_000)
    coordinate.click()
  }

  private func scrollIntoViewIfNeeded(_ element: XCUIElement) {
    guard element.exists else {
      return
    }

    let container = app.scrollViews["card-history"].firstMatch
    guard container.exists else {
      return
    }

    var attempts = 0
    while !container.frame.contains(element.frame) && attempts < 15 {
      let delta: CGFloat = element.frame.midX > container.frame.midX ? -30 : 30
      container.scroll(byDeltaX: delta, deltaY: 0)
      usleep(100_000)
      attempts += 1
    }
  }

  private func hover(_ element: XCUIElement) {
    element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.25)).hover()
    usleep(50_000)
    element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).hover()
    usleep(200_000)
  }

  private func focusSearch() {
    let field = app.textFields["card-search-field"].firstMatch
    if !field.exists { app.typeKey("f", modifierFlags: .command) }
    XCTAssertTrue(field.waitForExistence(timeout: 3), app.debugDescription)
  }

  private func search(_ string: String) {
    focusSearch()
    app.typeText(string)
    waitForSearch()
  }

  private func waitForSearch() {
    usleep(500_000)  // Allow the throttled search to refresh the visible cards.
  }

  private func assertExists(_ element: XCUIElement) {
    expectation(for: NSPredicate(format: "exists = 1"), evaluatedWith: element)
    waitForExpectations(timeout: 3)
  }

  private func assertNotExists(_ element: XCUIElement) {
    expectation(for: NSPredicate(format: "exists = 0"), evaluatedWith: element)
    waitForExpectations(timeout: 3)
  }

  private func assertPasteboardDataEquals(
    _ expected: Data?, forType: NSPasteboard.PasteboardType = .string
  ) {
    let predicate = NSPredicate { (object, _) -> Bool in
      guard let copy = object as? Data else {
        return false
      }

      return self.pasteboard.data(forType: forType) == copy
    }
    expectation(for: predicate, evaluatedWith: expected)
    waitForExpectations(timeout: 3)
  }

  private func assertPasteboardDataCountEquals(
    _ expected: Int, forType: NSPasteboard.PasteboardType = .string
  ) {
    let predicate = NSPredicate { (object, _) -> Bool in
      guard let count = object as? Int else {
        return false
      }

      return self.pasteboard.data(forType: forType)!.count == count
    }
    expectation(for: predicate, evaluatedWith: expected)
    waitForExpectations(timeout: 3)
  }

  private func assertPasteboardStringEquals(_ expected: String?, forType: NSPasteboard.PasteboardType = .string) {
      let predicate = NSPredicate { (object, _) -> Bool in
        guard let copy = object as? String else {
          return false
        }
        return self.pasteboard.string(forType: forType) == copy
      }
      expectation(for: predicate, evaluatedWith: expected)
      waitForExpectations(timeout: 3)
    }

  private func assertSearchFieldValue(_ string: String) {
    XCTAssertEqual(app.textFields["card-search-field"].firstMatch.value as? String, string)
  }

  private func confirmClear() {
    let button = app.buttons["confirmation-confirm"].firstMatch
    XCTAssertTrue(button.waitForExistence(timeout: 4), app.debugDescription)
    button.click()
    assertPopupDismissed()
  }
}
// swiftlint:enable type_body_length
// swiftlint:enable file_length
