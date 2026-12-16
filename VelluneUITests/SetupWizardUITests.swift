import AppKit
import XCTest

/// The preview job unpacks a signed, unmodified Release build on a fresh Mac.
/// Never launch an installed copy or write login items on a developer's Mac.
@MainActor
final class SetupWizardUITests: XCTestCase {
  func testFirstLaunchOfPackagedApp() throws {
    let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    let url = root.appending(path: "dist/FirstLaunch/Vellune.app")
    try XCTSkipUnless(FileManager.default.fileExists(atPath: url.path), "Requires the disposable preview job")
    continueAfterFailure = false
    let app = XCUIApplication(url: url)
    let window = app.windows["vellune-setup"].firstMatch
    let panel = app.dialogs.firstMatch
    let pasteboard = NSPasteboard.general
    pasteboard.clearContents()
    defer {
      app.terminate()
      pasteboard.clearContents()
    }

    func control(_ name: String) -> XCUIElement {
      let element = window.descendants(matching: .any)["setup-" + name].firstMatch
      XCTAssertTrue(element.waitForExistence(timeout: 5), app.debugDescription)
      return element
    }

    func capture(_ name: String) {
      let attachment = XCTAttachment(screenshot: window.screenshot())
      attachment.name = "Vellune-setup-" + name
      attachment.lifetime = .keepAlways
      add(attachment)
    }

    func choose(_ title: String) {
      let position = window.descendants(matching: .any)[title].firstMatch
      XCTAssertTrue(position.waitForExistence(timeout: 4), window.debugDescription)
      position.click()
    }

    func isOn(_ name: String) -> Bool {
      let value = control(name).value
      return (value as? NSNumber)?.boolValue ?? (value as? String == "1")
    }

    // Returning to a previous step preserves the draft. Exiting abandons it.
    app.launchArguments = ["-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN", "-AppleInterfaceStyle", "Dark"]
    app.launch()
    XCTAssertTrue(window.waitForExistence(timeout: 10), app.debugDescription)
    let size = window.frame.size
    XCTAssertLessThanOrEqual(size.width, 540)
    XCTAssertLessThanOrEqual(size.height, 520)
    XCTAssertFalse(panel.exists)
    XCTAssertTrue(window.staticTexts["欢迎使用 Vellune"].firstMatch.exists, window.debugDescription)
    capture("shortcut-zh")
    control("next").click()
    choose("底部")
    capture("position-zh")
    control("next").click()
    control("encryption").click()
    control("login").click()
    XCTAssertTrue(isOn("encryption") && isOn("login"), window.debugDescription)
    capture("privacy-zh")
    control("back").click()
    control("back").click()
    _ = control("shortcut")
    control("next").click()
    control("next").click()
    XCTAssertTrue(isOn("encryption") && isOn("login"))
    XCTAssertEqual(window.frame.size, size)
    app.terminate()

    app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
    app.launch()
    XCTAssertTrue(window.waitForExistence(timeout: 10), app.debugDescription)
    let recorder = control("shortcut")
    capture("shortcut")
    recorder.click()
    app.typeKey("j", modifierFlags: [.command, .option, .shift])
    control("next").click()
    choose("Top")
    capture("position")
    control("next").click()
    XCTAssertFalse(isOn("encryption") || isOn("login"), window.debugDescription)
    control("encryption").click()
    XCTAssertTrue(isOn("encryption"))
    capture("privacy")
    let before = "Copied before finishing setup"
    pasteboard.clearContents()
    XCTAssertTrue(pasteboard.setString(before, forType: .string))
    control("finish").click()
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
