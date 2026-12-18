import AppKit
import XCTest

/// Both flows require a disposable Mac. A local test run must never set up
/// a developer's account or enable recording on their system pasteboard.
@MainActor
final class SetupWizardUITests: XCTestCase {
  private func disposableDirectory(_ relativePath: String) throws -> URL {
    let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    let directory = root.appending(path: relativePath)
    let marker = directory.appending(path: ".disposable-runner")
    try XCTSkipUnless(FileManager.default.fileExists(atPath: marker.path), "Requires a disposable CI account")
    return directory
  }

  private func isOn(_ toggle: XCUIElement) -> Bool {
    XCTAssertTrue(toggle.waitForExistence(timeout: 4), toggle.debugDescription)
    let value = toggle.value
    if let number = value as? NSNumber { return number.boolValue }
    if let string = value as? String, ["0", "1"].contains(string) { return string == "1" }
    XCTFail("Missing switch value: \(toggle.debugDescription)")
    return false
  }

  func testUseDefaults() throws {
    _ = try disposableDirectory(".build-products")
    continueAfterFailure = false
    let app = XCUIApplication()
    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
    app.launch()
    defer { app.terminate() }
    let window = app.windows["vellune-setup"].firstMatch
    XCTAssertTrue(window.waitForExistence(timeout: 10), app.debugDescription)
    window.setupControl("title").click()
    let language = window.setupControl("language")
    language.click()
    app.menuItems["简体中文"].firstMatch.click()
    XCTAssertEqual(window.setupControl("title").label, "欢迎使用 Vellune")
    window.setupControl("language").click()
    app.menuItems["English"].firstMatch.click()
    XCTAssertEqual(window.setupControl("title").label, "Welcome to Vellune")
    let shortcut = window.setupControl("shortcut")
    let origin = shortcut.frame
    shortcut.click()
    XCTAssertEqual(shortcut.frame, origin)
    app.typeKey(.delete, modifierFlags: [])
    let restore = window.setupControl("restore")
    XCTAssertEqual(shortcut.frame, origin)
    restore.click()
    XCTAssertTrue(restore.waitForNonExistence(timeout: 3))
    XCTAssertEqual(shortcut.frame, origin)
    shortcut.click()
    app.typeKey("j", modifierFlags: [.command, .option, .shift])
    window.setupControl("next").click()
    window.chooseOption("Vertical")
    window.setupControl("next").click()
    window.chooseOption("Right")
    XCTAssertFalse(window.descendants(matching: .any)["Bottom"].exists)
    app.typeKey(.return, modifierFlags: [])
    _ = window.setupControl("accessibility")
    window.setupControl("encryption").click()
    window.setupControl("login").click()
    XCTAssertTrue(isOn(window.setupControl("encryption")) && isOn(window.setupControl("login")))
    app.typeKey(.escape, modifierFlags: [])
    _ = window.setupControl("position")
    window.setupControl("back").click()
    _ = window.setupControl("layout")
    window.setupControl("back").click()
    window.setupControl("defaults").click()
    XCTAssertTrue(window.waitForNonExistence(timeout: 8), app.debugDescription)
    let panel = app.dialogs.firstMatch
    XCTAssertTrue(panel.waitForExistence(timeout: 5))
    XCTAssertEqual(panel.frame.height, 346, accuracy: 2)
    XCTAssertTrue(panel.buttons["card-search-button"].waitForExistence(timeout: 3))
    app.typeKey("c", modifierFlags: [.command, .shift])
    XCTAssertTrue(panel.waitForNonExistence(timeout: 4))
    app.typeKey("c", modifierFlags: [.command, .shift])
    XCTAssertTrue(panel.waitForExistence(timeout: 4))
    panel.buttons["card-settings"].click()
    let settings = app.children(matching: .any).matching(identifier: "vellune-settings").firstMatch
    XCTAssertTrue(settings.waitForExistence(timeout: 5))
    let controls = settings.descendants(matching: .any)
    XCTAssertFalse(isOn(controls["launch-at-login"].firstMatch), settings.debugDescription)
    controls["settings-privacy"].firstMatch.click()
    XCTAssertFalse(isOn(controls["keychain-history"].firstMatch), settings.debugDescription)
  }

  func testFirstLaunchOfPackagedApp() throws {
    let url = try disposableDirectory("dist/FirstLaunch").appending(path: "Vellune.app")
    XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
    continueAfterFailure = false
    let app = XCUIApplication(url: url)
    let window = app.windows["vellune-setup"].firstMatch
    let panel = app.dialogs.firstMatch
    let pasteboard = NSPasteboard.general
    let originalAppearance = XCUIDevice.shared.appearance
    pasteboard.clearContents()
    defer {
      app.terminate()
      pasteboard.clearContents()
      XCUIDevice.shared.appearance = originalAppearance
    }

    func checkLayout(above button: String) {
      let content = window.setupControl("content").frame
      let navigation = window.setupControl(button).frame
      XCTAssertLessThan(content.maxY, navigation.minY)
      XCTAssertEqual(content.midY, (window.frame.minY + navigation.minY) / 2, accuracy: 2)
      let back = window.buttons["setup-back"].firstMatch
      if back.exists {
        XCTAssertEqual(back.frame.size, navigation.size)
      }
    }

    func checkButtonHeights(_ picker: String) {
      // The segmented control's accessibility frame includes a 1 pt inset
      // above and below the visible track on macOS.
      let track = window.setupControl(picker).frame.insetBy(dx: 0, dy: 1)
      for name in ["back", "next"] {
        XCTAssertEqual(window.setupControl(name).frame.height, track.height, accuracy: 1, name)
      }
    }

    func capture(_ name: String, above button: String = "next") {
      let attachment = XCTAttachment(screenshot: window.screenshot())
      attachment.name = "Vellune-setup-" + name
      attachment.lifetime = .keepAlways
      add(attachment)
      XCTAssertEqual(window.frame.size, CGSize(width: 480, height: 424))
      checkLayout(above: button)
    }

    // Returning to a previous step preserves the draft. Exiting abandons it.
    XCUIDevice.shared.appearance = .dark
    app.launchArguments = ["-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
    app.launch()
    XCTAssertTrue(window.waitForExistence(timeout: 10), app.debugDescription)
    XCTAssertFalse(panel.exists)
    XCTAssertEqual(window.setupControl("title").label, "欢迎使用 Vellune", window.debugDescription)
    window.setupControl("title").click()
    XCTAssertEqual(window.setupControl("next").label, "下一步")
    capture("shortcut-zh")
    app.typeKey("c", modifierFlags: [.command, .shift])
    XCTAssertTrue(window.exists && !panel.exists)
    window.setupControl("next").click()
    window.chooseOption("纵向")
    capture("layout-zh")
    checkButtonHeights("layout")
    window.setupControl("next").click()
    window.chooseOption("左侧")
    let chineseNext = window.setupControl("next")
    capture("position-zh")
    checkButtonHeights("position")
    chineseNext.click()
    window.setupControl("encryption").click()
    window.setupControl("login").click()
    XCTAssertTrue(isOn(window.setupControl("encryption")) && isOn(window.setupControl("login")), window.debugDescription)
    capture("privacy-zh", above: "finish")
    window.setupControl("back").click()
    window.setupControl("back").click()
    window.setupControl("back").click()
    _ = window.setupControl("shortcut")
    window.setupControl("next").click()
    window.setupControl("next").click()
    _ = window.setupControl("position")
    window.setupControl("next").click()
    XCTAssertTrue(isOn(window.setupControl("encryption")) && isOn(window.setupControl("login")))
    XCTAssertEqual(window.frame.size, CGSize(width: 480, height: 424))
    window.buttons[XCUIIdentifierCloseWindow].click()
    XCTAssertTrue(app.wait(for: .notRunning, timeout: 6))

    XCUIDevice.shared.appearance = .light
    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
    app.launch()
    XCTAssertTrue(window.waitForExistence(timeout: 10), app.debugDescription)
    XCTAssertEqual(window.setupControl("title").label, "Welcome to Vellune", window.debugDescription)
    window.setupControl("title").click()
    let recorder = window.setupControl("shortcut")
    capture("shortcut")
    recorder.click()
    app.typeKey("j", modifierFlags: [.command, .option, .shift])
    checkLayout(above: "next")
    window.setupControl("next").click()
    _ = window.setupControl("layout")
    capture("layout")
    checkButtonHeights("layout")
    window.setupControl("next").click()
    window.chooseOption("Top")
    let englishNext = window.setupControl("next")
    capture("position")
    checkButtonHeights("position")
    englishNext.click()
    XCTAssertFalse(isOn(window.setupControl("encryption")) || isOn(window.setupControl("login")), window.debugDescription)
    window.setupControl("encryption").click()
    XCTAssertTrue(isOn(window.setupControl("encryption")))
    capture("privacy", above: "finish")
    window.setupControl("back").click()
    window.setupControl("next").click()
    XCTAssertTrue(isOn(window.setupControl("encryption")))
    let before = "Copied before finishing setup"
    pasteboard.clearContents()
    XCTAssertTrue(pasteboard.setString(before, forType: .string))
    window.setupControl("finish").click()
    XCTAssertTrue(window.waitForNonExistence(timeout: 12), app.debugDescription)
    XCTAssertTrue(panel.waitForExistence(timeout: 6), app.debugDescription)
    let cards = panel.descendants(matching: .any).matching(identifier: "history-card")
    XCTAssertFalse(cards.firstMatch.exists)
    app.typeKey("j", modifierFlags: [.command, .option, .shift])
    XCTAssertTrue(panel.waitForNonExistence(timeout: 4), app.debugDescription)
    app.typeKey("j", modifierFlags: [.command, .option, .shift])
    XCTAssertTrue(panel.waitForExistence(timeout: 5), app.debugDescription)
    XCTAssertEqual(panel.frame.height, 322, accuracy: 2)
    XCTAssertEqual(cards.count, 0, "The pre-setup copy must not be recorded on the first poll.")
    pasteboard.clearContents()
    XCTAssertTrue(pasteboard.setString("First copy after setup", forType: .string))
    XCTAssertTrue(cards.firstMatch.waitForExistence(timeout: 5), panel.debugDescription)
    XCTAssertEqual(cards.count, 1)
    XCTAssertTrue(cards.firstMatch.label.contains("First copy after setup"))
  }
}

private extension XCUIElement {
  func setupControl(_ name: String) -> XCUIElement {
    let element = descendants(matching: .any)["setup-" + name].firstMatch
    XCTAssertTrue(element.waitForExistence(timeout: 5), debugDescription)
    return element
  }

  func chooseOption(_ title: String) {
    let option = descendants(matching: .any).matching(NSPredicate(
      format: "label == %@ OR title == %@ OR identifier == %@", title, title, title
    )).firstMatch
    XCTAssertTrue(option.waitForExistence(timeout: 4), debugDescription)
    option.click()
  }
}
