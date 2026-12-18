import AppKit
import Testing
import Defaults
@testable import Vellune

extension SharedStateTests {
  // swiftlint:disable type_body_length
  @MainActor
  final class ClipboardTests {
    let clipboard = Clipboard.shared
    let pasteboard = NSPasteboard.general
    let image: NSImage
    let coloredString = NSAttributedString(string: "foo",
                                           attributes: [.foregroundColor: NSColor.red])

    let dynamicType = NSPasteboard.PasteboardType(rawValue: "dyn.ah62d4qmxhk4d425try1g44pdsm11g55gsu1e82xnqzv")
    let fileURLType = NSPasteboard.PasteboardType.fileURL
    let htmlType = NSPasteboard.PasteboardType.html
    let rtfType = NSPasteboard.PasteboardType.rtf
    let stringType = NSPasteboard.PasteboardType.string
    let tiffType = NSPasteboard.PasteboardType.tiff
    let transientType = NSPasteboard.PasteboardType.transient
    let unknownType = NSPasteboard.PasteboardType(rawValue: "com.apple.AnnotationKit.AnnotationItem")

    let savedEnabledTypes = Defaults[.enabledPasteboardTypes]
    let savedRecordingMode = Defaults[.recordingMode]
    let savedIgnoreAllAppsExceptListed = Defaults[.ignoreAllAppsExceptListed]
    let savedIgnoredApps = Defaults[.ignoredApps]

    init() throws {
      image = try #require(NSImage(named: "NSInfo"))
      Defaults[.ignoreAllAppsExceptListed] = false
      Defaults[.recordingMode] = .active
      clipboard.clearHooks()
    }

    deinit {
      Defaults[.enabledPasteboardTypes] = savedEnabledTypes
      Defaults[.recordingMode] = savedRecordingMode
      Defaults[.ignoreAllAppsExceptListed] = savedIgnoreAllAppsExceptListed
      Defaults[.ignoredApps] = savedIgnoredApps
    }

    @Test("Changes listener and add hooks")
    func changesListenerAndAddHooks() async throws {
      let copies = try await waitForCopies(after: {
        pasteboard.declareTypes([.string], owner: nil)
        pasteboard.setString("bar", forType: .string)
      })
      #expect(copies.count == 1)
    }

    @Test("Ignore string with only spaces")
    func ignoreStringWithOnlySpaces() async throws {
      let copies = try await waitForCopies(expectingCopy: false, after: {
        pasteboard.declareTypes([.string], owner: nil)
        pasteboard.setString(" ", forType: .string)
      })
      #expect(copies.isEmpty)
    }

    @Test("Ignore string with only newlines")
    func ignoreStringWithOnlyNewlines() async throws {
      let copies = try await waitForCopies(expectingCopy: false, after: {
        pasteboard.declareTypes([.string], owner: nil)
        pasteboard.setString("\n", forType: .string)
      })
      #expect(copies.isEmpty)
    }

    @Test("Does not ignore RTF")
    func doesNotIgnoreRTF() async throws {
      let copies = try await waitForCopies(after: {
        let rtf = NSAttributedString(string: "foo").rtf(
          from: NSRange(0...2),
          documentAttributes: [:]
        )
        pasteboard.declareTypes([.rtf], owner: nil)
        pasteboard.setData(rtf, forType: .rtf)
      })
      #expect(copies.count == 1)
    }

    @Test("Does not ignore HTML")
    func doesNotIgnoreHTML() async throws {
      let copies = try await waitForCopies(after: {
        pasteboard.declareTypes([.html], owner: nil)
        pasteboard.setString("foo", forType: .html)
      })
      #expect(copies.count == 1)
    }

    @Test("Upgrading preserves a pause or a single skip only once",
          arguments: [RecordingMode.active, .paused, .skipNext])
    func upgradeRecordingMode(_ mode: RecordingMode) throws {
      let name = "Vellune.Tests." + UUID().uuidString
      let defaults = try #require(UserDefaults(suiteName: name))
      defer { defaults.removePersistentDomain(forName: name) }
      defaults.register(defaults: ["recordingMode": RecordingMode.active.rawValue])
      defaults.set(mode.isPaused, forKey: "ignoreEvents")
      defaults.set(mode == .skipNext, forKey: "ignoreOnlyNextEvent")
      RecordingMode.migrate(in: defaults, domain: name)
      let saved = defaults.persistentDomain(forName: name)
      #expect(saved?["recordingMode"] as? String == mode.rawValue)
      defaults.set(!mode.isPaused, forKey: "ignoreEvents")
      defaults.set(false, forKey: "ignoreOnlyNextEvent")
      RecordingMode.migrate(in: defaults, domain: name)
      #expect(defaults.string(forKey: "recordingMode") == mode.rawValue)
    }

    @Test("Manual pause rejects copies until resumed")
    func manualPause() async throws {
      clipboard.setPaused(true)
      let copies = try await waitForCopies(expectingCopy: false, after: {
        pasteboard.declareTypes([.string], owner: nil)
        pasteboard.setString("foo", forType: .string)
      })
      #expect(copies.isEmpty)
      #expect(Defaults[.recordingMode] == .paused)
    }

    @Test("The menu bar can pause for exactly one copy")
    func skipOneCopy() {
      var count = 0
      clipboard.onNewCopy { _ in count += 1 }
      defer { clipboard.clearHooks() }
      clipboard.setPaused(true, skipOne: true)
      pasteboard.clearContents()
      pasteboard.setString("skip this fixture", forType: .string)
      clipboard.checkForChangesInPasteboard()
      #expect(Defaults[.recordingMode] == .active)
      #expect(count == 0)
      pasteboard.clearContents()
      pasteboard.setString("keep this fixture", forType: .string)
      clipboard.checkForChangesInPasteboard()
      #expect(count == 1)
    }

    @Test("Resuming before the poll never admits a copy made while paused")
    func pendingPausedCopy() {
      clipboard.setPaused(true)
      pasteboard.clearContents()
      pasteboard.setString("paused test fixture", forType: .string)
      clipboard.setPaused(false)
      #expect(clipboard.changeCount == pasteboard.changeCount)
      #expect(Defaults[.recordingMode] == .active)
    }

    @Test("Ignore application")
    func ignoreApplication() async throws {
      Defaults[.ignoredApps] = [try frontmostAppBundleIdentifier()]

      let copies = try await waitForCopies(expectingCopy: false, after: {
        pasteboard.declareTypes([.string], owner: nil)
        pasteboard.setString("bar", forType: .string)
      })
      #expect(copies.isEmpty)
    }

    @Test("Ignore all applications except")
    func ignoreAllApplicationsExcept() async throws {
      Defaults[.ignoreAllAppsExceptListed] = true
      Defaults[.ignoredApps] = [try frontmostAppBundleIdentifier()]

      let copies = try await waitForCopies(after: {
        pasteboard.declareTypes([.string], owner: nil)
        pasteboard.setString("bar", forType: .string)
      })
      #expect(copies.count == 1)
    }

    @Test("An excluded source cannot be recorded via a foreground application")
    func ignoreDeclaredSource() async throws {
      Defaults[.ignoredApps] = ["org.example.private"]
      let copies = try await waitForCopies(expectingCopy: false, after: {
        let item = NSPasteboardItem()
        item.setString("test", forType: .string)
        item.setString("org.example.private", forType: .source)
        pasteboard.clearContents()
        pasteboard.writeObjects([item])
      })
      #expect(copies.isEmpty)
    }

    @Test("Leaving an excluded application discards a pending copy")
    func ignoreQuickApplicationSwitch() {
      var count = 0
      clipboard.onNewCopy { _ in count += 1 }
      Defaults[.ignoredApps] = ["org.example.private"]
      pasteboard.clearContents()
      pasteboard.setString("test", forType: .string)
      clipboard.discardIfExcluded("org.example.private")
      clipboard.checkForChangesInPasteboard()
      #expect(count == 0)
      #expect(clipboard.changeCount == pasteboard.changeCount)
    }

    @Test("An invalid rule cannot mask a valid exclusion")
    func ignorePatternAfterInvalidRule() {
      let original = Defaults[.ignoreRegexp]
      defer { Defaults[.ignoreRegexp] = original }
      var count = 0
      clipboard.onNewCopy { _ in count += 1 }
      Defaults[.ignoreRegexp] = ["[", "^blocked"]
      pasteboard.clearContents()
      pasteboard.setString("blocked copy", forType: .string)
      clipboard.checkForChangesInPasteboard()
      #expect(count == 0)
      pasteboard.clearContents()
      pasteboard.setString("permitted copy", forType: .string)
      clipboard.checkForChangesInPasteboard()
      #expect(count == 1)
    }

    @Test("A private item excludes the entire multi-item write, including alternative formats")
    func excludeWholeCopy() {
      let original = Defaults[.ignoreRegexp]
      defer { Defaults[.ignoreRegexp] = original }
      Defaults[.ignoreRegexp] = ["^private"]
      Defaults[.ignoredApps] = ["org.example.private"]
      var count = 0
      clipboard.onNewCopy { _ in count += 1 }
      for marker in ["pattern", "source", "concealed"] {
        let other = NSPasteboardItem()
        other.setData(image.tiffRepresentation!, forType: .tiff)
        let item = NSPasteboardItem()
        item.setString(marker == "pattern" ? "private" : "sample", forType: .string)
        if marker == "source" { item.setString("Org.Example.Private", forType: .source) }
        if marker == "concealed" { item.setString("", forType: .concealed) }
        pasteboard.clearContents()
        #expect(pasteboard.writeObjects([other, item]))
        clipboard.checkForChangesInPasteboard()
        #expect(count == 0)
      }
    }

    @Test("Ignore transient types")
    func ignoreTransientTypes() async throws {
      let copies = try await waitForCopies(expectingCopy: false, after: {
        pasteboard.declareTypes([.string, transientType], owner: nil)
        pasteboard.setString("bar", forType: .string)
      })
      #expect(copies.isEmpty)
    }

    @Test("Known private pasteboard markers always protect the entire copy",
          arguments: ["com.agilebits.onepassword", "net.antelle.keeweb", "de.petermaurer.TransientPasteboardType"])
    func privateTypes(_ marker: String) async throws {
      let copies = try await waitForCopies(expectingCopy: false, after: {
        pasteboard.declareTypes([.string, NSPasteboard.PasteboardType(marker)], owner: nil)
        pasteboard.setString("private", forType: .string)
      })
      #expect(copies.isEmpty)
    }

    @Test("Ignore copies with unknown types")
    func ignoreCopiesWithUnknownTypes() async throws {
      let copies = try await waitForCopies(expectingCopy: false, after: {
        pasteboard.declareTypes([unknownType], owner: nil)
        pasteboard.setString(" ", forType: unknownType)
      })
      #expect(copies.isEmpty)
    }

    @Test("Copy")
    func copy() {
      let imageData = image.tiffRepresentation!
      let contents = [
        HistoryItemContent(type: stringType.rawValue, value: "foo".data(using: .utf8)!),
        HistoryItemContent(type: tiffType.rawValue, value: imageData),
        HistoryItemContent(type: fileURLType.rawValue, value: "file://foo.bar".data(using: .utf8)!)
      ]
      let item = HistoryItem()
      Storage.shared.context.insert(item)
      item.contents = contents
      item.application = "com.foo.bar"
      clipboard.copy(item)
      #expect(pasteboard.string(forType: .string) == "foo")
      #expect(pasteboard.data(forType: .tiff) == imageData)
      #expect(pasteboard.string(forType: .fileURL) == "file://foo.bar")
      #expect(pasteboard.string(forType: .fromVellune) == "")
      #expect(pasteboard.string(forType: .source) == "com.foo.bar")
    }

    @Test("Copy string")
    func copyString() {
      clipboard.copyInVellune("foo")
      #expect(pasteboard.string(forType: .string) == "foo")
      #expect(pasteboard.string(forType: .source) == NSPasteboard.PasteboardType.fromVellune.rawValue)
    }

    @Test("Copy without formatting")
    func copyWithoutFormatting() {
      let contents = [
        HistoryItemContent(type: stringType.rawValue, value: "foo".data(using: .utf8)!),
        HistoryItemContent(type: fileURLType.rawValue, value: "file://foo.bar".data(using: .utf8)!),
        HistoryItemContent(type: rtfType.rawValue,
                           value: coloredString.rtf(from: NSRange(location: 0, length: coloredString.length),
                                                    documentAttributes: [:]))
      ]
      let item = HistoryItem()
      Storage.shared.context.insert(item)
      item.contents = contents
      item.application = "com.foo.bar"
      clipboard.copy(item, removeFormatting: true)
      #expect(pasteboard.string(forType: .string) == "foo")
      #expect(pasteboard.string(forType: .fromVellune) == "")
      #expect(pasteboard.string(forType: .source) == "com.foo.bar")
      #expect(pasteboard.string(forType: .fileURL) == "file://foo.bar")
      #expect(pasteboard.data(forType: .rtf) == nil)
    }

    @Test("Handles items without data")
    func handlesItemsWithoutData() async throws {
      pasteboard.clearContents()

      let copies = try await waitForCopies(after: {
        pasteboard.declareTypes([.fileURL, .string], owner: nil)
        // fileURL is left without data
        pasteboard.setString("bar", forType: .string)
      })
      #expect(copies.count == 1)
    }

    @Test("Merges multiple items")
    func mergesMultipleItems() async throws {
      let item1 = NSPasteboardItem()
      item1.setString("foo", forType: .string)
      let item2 = NSPasteboardItem()
      item2.setData(image.tiffRepresentation!, forType: .tiff)

      let copies = try await waitForCopies(after: {
        pasteboard.clearContents()
        pasteboard.writeObjects([item1, item2])
      })
      let copied = try #require(copies.first)
      #expect(copies.count == 1)
      #expect(
        Set(copied.contents.map({ $0.type })) ==
        Set([tiffType.rawValue, stringType.rawValue])
      )
    }

    @Test("Removes disabled types")
    func removesDisabledTypes() async throws {
      Defaults[.enabledPasteboardTypes] = [.fileURL]

      let item = NSPasteboardItem()
      item.setString("foo", forType: .string)
      item.setData(image.tiffRepresentation!, forType: .tiff)
      item.setData("file://foo.bar".data(using: .utf8)!, forType: .fileURL)

      let copies = try await waitForCopies(after: {
        pasteboard.clearContents()
        pasteboard.writeObjects([item])
      })
      let copied = try #require(copies.first)
      #expect(copies.count == 1)
      #expect(copied.contents.map({ $0.type }) == [fileURLType.rawValue])
    }

    @Test("Removes dynamic types")
    func removesDynamicTypes() async throws {
      let item = NSPasteboardItem()
      item.setString("foo", forType: .string)
      item.setData("".data(using: .utf8)!, forType: dynamicType)

      let copies = try await waitForCopies(after: {
        pasteboard.clearContents()
        pasteboard.writeObjects([item])
      })
      let copied = try #require(copies.first)
      #expect(copies.count == 1)
      #expect(copied.contents.map({ $0.type }) == [stringType.rawValue])
    }

    @Test("Does not store Safari web archive")
    func doesNotStoreSafariWebArchive() async throws {
      let webArchive = NSPasteboard.PasteboardType.safariWebArchive

      let item = NSPasteboardItem()
      item.setString("hello from safari", forType: .string)
      item.setData(Data(repeating: 0x61, count: 1024 * 1024), forType: webArchive)

      let copies = try await waitForCopies(after: {
        pasteboard.clearContents()
        pasteboard.writeObjects([item])
      })
      let copied = try #require(copies.first)
      #expect(copies.count == 1)
      #expect(Set(copied.contents.map(\.type)) == [stringType.rawValue])
    }

    private func waitForCopies(expectingCopy: Bool = true, after trigger: () -> Void) async throws -> [HistoryItem] {
      var copies: [HistoryItem] = []
      clipboard.onNewCopy { copies.append($0) }
      clipboard.start()
      trigger()
      let deadline = ContinuousClock.now + .seconds(2)
      while (!expectingCopy || copies.isEmpty) && ContinuousClock.now < deadline {
        try await Task.sleep(for: .milliseconds(50))
      }
      return copies
    }

    private func frontmostAppBundleIdentifier() throws -> String {
      guard let bundleIdentifier = NSWorkspace.shared.frontmostApplication?.bundleIdentifier else {
        try Test.cancel("No frontmost application to attribute a copy to")
      }

      return bundleIdentifier
    }
  }
  // swiftlint:enable type_body_length
}
